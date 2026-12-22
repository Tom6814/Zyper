use anyhow::{Context, Result, anyhow};
use flutter_rust_bridge::{DartFnFuture, frb};
use rquickjs_playground::{
    AsyncHostRuntime, HttpClientConfig, configure_http_client, configure_js_error_stack,
    configure_log_http_endpoint, register_bridge_route_sync_handler,
    register_load_plugin_config_handler, register_save_plugin_config_handler,
};
use serde_json::{Value, json};
use std::borrow::Cow;
use std::collections::{HashMap, HashSet};
use std::path::PathBuf;
use std::sync::{Arc, Mutex, OnceLock};
use tokio::sync::{Mutex as AsyncMutex, RwLock};

type QjsRuntimeMap = HashMap<String, Arc<AsyncHostRuntime>>;
type QjsInFlightTaskMap = HashMap<String, HashSet<u64>>;
type PersistentCallback =
    Arc<dyn Fn(String, String, String) -> DartFnFuture<String> + Send + Sync + 'static>;

static QJS_RUNTIMES: OnceLock<RwLock<QjsRuntimeMap>> = OnceLock::new();
static QJS_IN_FLIGHT_TASKS: OnceLock<RwLock<QjsInFlightTaskMap>> = OnceLock::new();
static QJS_RUNTIME_INIT_LOCK: OnceLock<AsyncMutex<()>> = OnceLock::new();
static DART_CALLBACK_RT: OnceLock<Mutex<tokio::runtime::Runtime>> = OnceLock::new();
static QJS_BYTECODE_CACHE: OnceLock<RwLock<HashMap<u64, Vec<u8>>>> = OnceLock::new();

const BIKA_JS_BUNDLE: &str = include_str!("../../assets/bikaComic.bundle.cjs");
const JM_JS_BUNDLE: &str = include_str!("../../assets/JmComic.bundle.cjs");
const DEFAULT_RUNTIME_NAME: &str = "default";
const QJS_RUNTIME_CANCELLED_ERROR_CODE: &str = "__QJS_RUNTIME_CANCELLED__";
const QJS_PERSISTENT_BYTECODE_VERSION: &str = "zyper-watch-v1";
const HOST_CACHE_VALUE_MAX_BYTES: usize = 500 * 1024;

// v2 的 Dart 层仍调用低阶 bikaRequest/jmRequest；新版上游插件改为在
// init/login 后自己维护授权状态。这个极小 shim 只同步 v2 传入的 token，
// 不改变插件请求、签名或返回值结构。
const V2_PLUGIN_COMPAT_SHIM: &str = r#"
;(() => {
  try {
    const api = module && module.exports ? module.exports : exports;
    if (!api || !globalThis.bridge || typeof globalThis.bridge.call !== "function") return;
    const saveConfig = async (key, value) => {
      try { await globalThis.bridge.call("save_plugin_config", key, JSON.stringify(value)); } catch (_) {}
    };
    const setCache = async (key, value) => {
      try { await globalThis.bridge.call("cache.set", key, value); } catch (_) {}
    };
    const deleteCache = async (key) => {
      try { await globalThis.bridge.call("cache.delete", key); } catch (_) {}
    };

    if (typeof api.bikaRequest === "function" && !api.bikaRequest.__zyperV2Compat) {
      let initSucceeded = false;
      let runtimeApiBase = "";
      if (typeof api.init === "function" && !api.init.__zyperV2Compat) {
        const originalInit = api.init;
        const wrappedInit = async function(...args) {
          try {
            const result = await originalInit.apply(this, args);
            initSucceeded = true;
            try {
              const base = result && result.data && result.data.apiBase;
              if (typeof base === "string" && base.trim()) runtimeApiBase = base.trim();
            } catch (_) {}
            return result;
          } catch (error) {
            initSucceeded = false;
            throw error;
          }
        };
        wrappedInit.__zyperV2Compat = true;
        api.init = wrappedInit;
        try { exports.init = wrappedInit; } catch (_) {}
      }

      const original = api.bikaRequest;
      const wrapped = async function(payload = {}) {
        if (!initSucceeded && typeof api.init === "function") {
          try { await api.init(); } catch (_) {}
        }
        const token = String((payload && (payload.authorization || (payload.settings && payload.settings.authorization))) || "").trim();
        await saveConfig("auth.authorization", token);
        let nextPayload = payload;
        try {
          const input = String((payload && payload.url) || "").trim();
          if (input && runtimeApiBase) {
            const requestUrl = new URL(input);
            const baseUrl = new URL(runtimeApiBase);
            if (requestUrl.host.startsWith("picaapi.") && requestUrl.host !== baseUrl.host) {
              requestUrl.protocol = baseUrl.protocol;
              requestUrl.host = baseUrl.host;
              nextPayload = { ...payload, url: requestUrl.toString() };
            }
          }
        } catch (_) {}
        return original.call(this, nextPayload);
      };
      wrapped.__zyperV2Compat = true;
      api.bikaRequest = wrapped;
      try { exports.bikaRequest = wrapped; } catch (_) {}
    }

    if (typeof api.jmRequest === "function" && !api.jmRequest.__zyperV2Compat) {
      let runtimeImageBase = "";
      let initSucceeded = false;
      if (typeof api.init === "function" && !api.init.__zyperV2Compat) {
        const originalInit = api.init;
        const wrappedInit = async function(...args) {
          let result;
          try {
            result = await originalInit.apply(this, args);
            initSucceeded = true;
          } catch (error) {
            initSucceeded = false;
            throw error;
          }
          try {
            const base = result && result.data && result.data.runtimeImageBaseUrl;
            if (typeof base === "string" && base.trim()) runtimeImageBase = base.trim();
          } catch (_) {}
          return result;
        };
        wrappedInit.__zyperV2Compat = true;
        api.init = wrappedInit;
        try { exports.init = wrappedInit; } catch (_) {}
      }

      const original = api.jmRequest;
      const wrapped = async function(payload = {}) {
        if (!initSucceeded && typeof api.init === "function") {
          try { await api.init(); } catch (_) {}
        }
        if (payload && Object.prototype.hasOwnProperty.call(payload, "jwtToken")) {
          const token = String(payload.jwtToken || "").trim();
          if (token) await setCache("JmComic::jwt", token);
          else await deleteCache("JmComic::jwt");
        }
        return original.call(this, payload);
      };
      wrapped.__zyperV2Compat = true;
      api.jmRequest = wrapped;
      try { exports.jmRequest = wrapped; } catch (_) {}

      if (typeof api.fetchImageBytes === "function" && !api.fetchImageBytes.__zyperV2Compat) {
        const originalFetchImageBytes = api.fetchImageBytes;
        const wrappedFetchImageBytes = async function(payload = {}) {
          let nextPayload = payload;
          try {
            const input = String((payload && payload.url) || "").trim();
            if (input && runtimeImageBase) {
              const imageUrl = new URL(input);
              const runtimeUrl = new URL(runtimeImageBase);
              if (/jm/i.test(imageUrl.host) && imageUrl.host !== runtimeUrl.host) {
                imageUrl.protocol = runtimeUrl.protocol;
                imageUrl.host = runtimeUrl.host;
                nextPayload = { ...payload, url: imageUrl.toString() };
              }
            }
          } catch (_) {}
          return originalFetchImageBytes.call(this, nextPayload);
        };
        wrappedFetchImageBytes.__zyperV2Compat = true;
        api.fetchImageBytes = wrappedFetchImageBytes;
        try { exports.fetchImageBytes = wrappedFetchImageBytes; } catch (_) {}
      }
    }
  } catch (_) {}
})();
"#;

static HOST_CACHE_STORE: OnceLock<Mutex<HashMap<String, Value>>> = OnceLock::new();
static PLUGIN_BRIDGE_ROUTES_ONCE: std::sync::Once = std::sync::Once::new();

fn host_cache_store() -> &'static Mutex<HashMap<String, Value>> {
    HOST_CACHE_STORE.get_or_init(|| Mutex::new(HashMap::new()))
}

fn scoped_route_key(runtime: &str, key: &str) -> String {
    format!("{runtime}::{key}")
}

fn cache_key_arg(args: &[Value], route: &str) -> Result<String> {
    args.first()
        .and_then(Value::as_str)
        .map(str::to_owned)
        .ok_or_else(|| anyhow!("{route} 参数无效: 缺少 key"))
}

fn cache_value_size_exceeds_limit(value: &Value) -> bool {
    serde_json::to_vec(value)
        .map(|bytes| bytes.len() > HOST_CACHE_VALUE_MAX_BYTES)
        .unwrap_or(true)
}

fn handle_cache_get(runtime: String, args: Vec<Value>) -> Result<Value> {
    let key = cache_key_arg(&args, "cache.get")?;
    let fallback = args.get(1).cloned().unwrap_or(Value::Null);
    let cache = host_cache_store()
        .lock()
        .map_err(|_| anyhow!("插件 cache 锁已损坏"))?;
    Ok(cache
        .get(&scoped_route_key(&runtime, &key))
        .cloned()
        .unwrap_or(fallback))
}

fn handle_cache_set(runtime: String, args: Vec<Value>) -> Result<Value> {
    let key = cache_key_arg(&args, "cache.set")?;
    let value = args.get(1).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&value) {
        return Ok(json!(false));
    }
    host_cache_store()
        .lock()
        .map_err(|_| anyhow!("插件 cache 锁已损坏"))?
        .insert(scoped_route_key(&runtime, &key), value);
    Ok(json!(true))
}

fn handle_cache_set_if_absent(runtime: String, args: Vec<Value>) -> Result<Value> {
    let key = cache_key_arg(&args, "cache.set_if_absent")?;
    let value = args.get(1).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&value) {
        return Ok(json!(false));
    }
    let mut cache = host_cache_store()
        .lock()
        .map_err(|_| anyhow!("插件 cache 锁已损坏"))?;
    let inserted = match cache.entry(scoped_route_key(&runtime, &key)) {
        std::collections::hash_map::Entry::Vacant(entry) => {
            entry.insert(value);
            true
        }
        std::collections::hash_map::Entry::Occupied(_) => false,
    };
    Ok(json!(inserted))
}

fn handle_cache_compare_and_set(runtime: String, args: Vec<Value>) -> Result<Value> {
    let key = cache_key_arg(&args, "cache.compare_and_set")?;
    let expected = args.get(1).cloned().unwrap_or(Value::Null);
    let next = args.get(2).cloned().unwrap_or(Value::Null);
    if cache_value_size_exceeds_limit(&next) {
        return Ok(json!(false));
    }
    let mut cache = host_cache_store()
        .lock()
        .map_err(|_| anyhow!("插件 cache 锁已损坏"))?;
    let scoped_key = scoped_route_key(&runtime, &key);
    let updated = match cache.get_mut(&scoped_key) {
        Some(current) if *current == expected => {
            *current = next;
            true
        }
        _ => false,
    };
    Ok(json!(updated))
}

fn handle_cache_delete(runtime: String, args: Vec<Value>) -> Result<Value> {
    let key = cache_key_arg(&args, "cache.delete")?;
    let deleted = host_cache_store()
        .lock()
        .map_err(|_| anyhow!("插件 cache 锁已损坏"))?
        .remove(&scoped_route_key(&runtime, &key))
        .is_some();
    Ok(json!(deleted))
}

fn handle_opencc_convert(args: Vec<Value>) -> Result<Value> {
    let arg = args
        .first()
        .ok_or_else(|| anyhow!("opencc 需要一个 JSON 参数"))?;
    let obj = arg
        .as_object()
        .ok_or_else(|| anyhow!("opencc 参数必须是 JSON object"))?;
    let text = obj
        .get("text")
        .and_then(Value::as_str)
        .ok_or_else(|| anyhow!("opencc 参数缺少 text"))?;
    let config = obj
        .get("config")
        .and_then(Value::as_str)
        .unwrap_or("t2s.json")
        .to_ascii_lowercase();
    let target = if config.contains("2s") || config.contains("hans") || config.contains("cn") {
        zhconv::Variant::ZhCN
    } else if config.contains("tw") {
        zhconv::Variant::ZhTW
    } else {
        zhconv::Variant::ZhHant
    };
    Ok(json!(zhconv::zhconv(text, target)))
}

fn ensure_plugin_bridge_routes() {
    PLUGIN_BRIDGE_ROUTES_ONCE.call_once(|| {
        for route in ["cache.get", "cache.get.sync"] {
            let _ = register_bridge_route_sync_handler(route, |runtime, args| {
                handle_cache_get(runtime, args)
            });
        }
        for route in ["cache.set", "cache.set.sync"] {
            let _ = register_bridge_route_sync_handler(route, |runtime, args| {
                handle_cache_set(runtime, args)
            });
        }
        let _ = register_bridge_route_sync_handler("cache.set_if_absent", |runtime, args| {
            handle_cache_set_if_absent(runtime, args)
        });
        let _ = register_bridge_route_sync_handler("cache.compare_and_set", |runtime, args| {
            handle_cache_compare_and_set(runtime, args)
        });
        let _ = register_bridge_route_sync_handler("cache.delete", |runtime, args| {
            handle_cache_delete(runtime, args)
        });
        // 新版插件用宿主版本判断是否启用域名前置。Zyper 的交互层仍是 v2，
        // 但网络宿主已经具备该能力；v2 低阶接口不会触碰 v3-only UI/schema 分支。
        let _ =
            register_bridge_route_sync_handler("dart.getAppVersion", |_, _| Ok(json!("3.0.38")));
        let _ = register_bridge_route_sync_handler("flutter.showToast", |_, _| Ok(Value::Null));
        let _ = register_bridge_route_sync_handler("opencc.convert", |_, args| {
            handle_opencc_convert(args)
        });
    });
}

fn qjs_runtime_map() -> &'static RwLock<QjsRuntimeMap> {
    QJS_RUNTIMES.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_in_flight_task_map() -> &'static RwLock<QjsInFlightTaskMap> {
    QJS_IN_FLIGHT_TASKS.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_bytecode_cache() -> &'static RwLock<HashMap<u64, Vec<u8>>> {
    QJS_BYTECODE_CACHE.get_or_init(|| RwLock::new(HashMap::new()))
}

fn qjs_bytecode_cache_dir() -> PathBuf {
    #[cfg(target_os = "android")]
    {
        return PathBuf::from("/data/data/com.zyper.app/files/qjs_bytecode");
    }

    #[cfg(not(target_os = "android"))]
    {
        std::env::temp_dir().join("zyper_qjs_bytecode")
    }
}

fn qjs_bytecode_cache_file(source_hash: u64) -> PathBuf {
    qjs_bytecode_cache_dir().join(format!("{source_hash:016x}.bzbc"))
}

async fn read_persistent_bytecode(source_hash: u64) -> Option<Vec<u8>> {
    tokio::fs::read(qjs_bytecode_cache_file(source_hash))
        .await
        .ok()
}

async fn write_persistent_bytecode(source_hash: u64, blob: &[u8]) {
    let path = qjs_bytecode_cache_file(source_hash);
    let Some(parent) = path.parent() else {
        return;
    };
    if tokio::fs::create_dir_all(parent).await.is_err() {
        return;
    }

    let tmp_path = path.with_extension("tmp");
    if tokio::fs::write(&tmp_path, blob).await.is_err() {
        return;
    }
    let _ = tokio::fs::rename(&tmp_path, &path).await;
}

fn qjs_runtime_init_lock() -> &'static AsyncMutex<()> {
    QJS_RUNTIME_INIT_LOCK.get_or_init(|| AsyncMutex::new(()))
}

fn dart_callback_runtime() -> Result<&'static Mutex<tokio::runtime::Runtime>> {
    if let Some(rt) = DART_CALLBACK_RT.get() {
        return Ok(rt);
    }

    let runtime = tokio::runtime::Builder::new_current_thread()
        .enable_all()
        .build()
        .map_err(|err| anyhow!(err.to_string()))?;

    match DART_CALLBACK_RT.set(Mutex::new(runtime)) {
        Ok(()) => Ok(DART_CALLBACK_RT
            .get()
            .expect("dart callback runtime 初始化后必须可读取")),
        Err(_runtime) => Ok(DART_CALLBACK_RT
            .get()
            .expect("dart callback runtime 并发初始化后必须可读取")),
    }
}

async fn create_qjs_runtime(runtime_name: &str) -> Result<AsyncHostRuntime> {
    ensure_plugin_bridge_routes();
    let runtime = AsyncHostRuntime::new(runtime_name).map_err(|err| anyhow!(err))?;
    let init_script = r#"(async () => {
            return "ok";
    })()"#;
    let task = runtime
        .spawn(init_script)
        .map_err(|err| anyhow!("提交 QJS 初始化任务失败: {err}"))?;
    task.wait_async()
        .await
        .map_err(|err| anyhow!("等待 QJS 初始化任务失败: {err}"))?;
    Ok(runtime)
}

async fn qjs_runtime(runtime_name: &str) -> Result<Arc<AsyncHostRuntime>> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!("runtime_name 不能为空"));
    }

    {
        let map = qjs_runtime_map().read().await;
        if let Some(runtime) = map.get(runtime_name) {
            return Ok(runtime.clone());
        }
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    {
        let map = qjs_runtime_map().read().await;
        if let Some(runtime) = map.get(runtime_name) {
            return Ok(runtime.clone());
        }
    }

    let new_runtime = Arc::new(create_qjs_runtime(runtime_name).await?);

    let mut map = qjs_runtime_map().write().await;
    map.insert(runtime_name.to_owned(), new_runtime.clone());

    tracing::info!(
        "新建了一个 qjs 实例: {runtime_name}，thread id : {:?}",
        std::thread::current().id()
    );
    Ok(new_runtime)
}

async fn create_qjs_runtime_with_bundle(
    runtime_name: &str,
    bundle_name: &str,
    bundle_js: &str,
) -> Result<()> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!("runtime_name 不能为空"));
    }
    if bundle_name.trim().is_empty() {
        return Err(anyhow!("bundle_name 不能为空"));
    }
    if bundle_js.trim().is_empty() {
        return Err(anyhow!("bundle_js 不能为空"));
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    {
        let map = qjs_runtime_map().read().await;
        if let Some(existing_runtime) = map.get(runtime_name) {
            replace_bundle_inner(existing_runtime, bundle_name, bundle_js).await?;
            tracing::info!("复用 qjs 实例并替换 bundle: {runtime_name} -> {bundle_name}");
            return Ok(());
        }
    }

    let new_runtime = Arc::new(create_qjs_runtime(runtime_name).await?);
    load_bundle_inner(&new_runtime, bundle_name, bundle_js).await?;
    initialize_bundle_inner(&new_runtime, bundle_name).await;

    let mut map = qjs_runtime_map().write().await;
    map.insert(runtime_name.to_owned(), new_runtime);

    tracing::info!("新建 qjs 实例并加载 bundle: {runtime_name} -> {bundle_name}");
    Ok(())
}

fn parse_args_array(args_json: &str) -> Result<Value> {
    let args: Value = serde_json::from_str(args_json).context("调用参数不是合法 JSON")?;
    Ok(match args {
        Value::Array(_) => args,
        Value::Null => Value::Array(Vec::new()),
        other => Value::Array(vec![other]),
    })
}

fn is_cancelled_error_text(message: &str) -> bool {
    let lower = message.to_ascii_lowercase();
    lower.contains("cancel")
        || lower.contains("abort")
        || lower.contains("interrupted")
        || message.contains("取消")
}

fn parse_ok_json_payload(raw: &str) -> Result<Value> {
    let payload: Value = serde_json::from_str(raw).context("解析 JS 返回 JSON 失败")?;
    if payload.get("ok").and_then(Value::as_bool) == Some(true) {
        Ok(payload.get("data").cloned().unwrap_or(Value::Null))
    } else {
        let error_message = payload
            .get("error")
            .and_then(Value::as_str)
            .unwrap_or("执行失败");
        if is_cancelled_error_text(error_message) {
            tracing::info!("QJS 任务被取消(解析返回体): {error_message}");
            return Err(anyhow!(QJS_RUNTIME_CANCELLED_ERROR_CODE));
        }
        Err(anyhow!("{}", error_message))
    }
}

async fn insert_runtime_task_id(runtime_name: &str, task_id: u64) {
    let mut map = qjs_in_flight_task_map().write().await;
    map.entry(runtime_name.to_owned())
        .or_default()
        .insert(task_id);
}

async fn remove_runtime_task_id(runtime_name: &str, task_id: u64) {
    let mut map = qjs_in_flight_task_map().write().await;
    let Some(task_ids) = map.get_mut(runtime_name) else {
        return;
    };
    task_ids.remove(&task_id);
    if task_ids.is_empty() {
        map.remove(runtime_name);
    }
}

async fn take_runtime_task_ids(runtime_name: &str) -> Vec<u64> {
    let mut map = qjs_in_flight_task_map().write().await;
    let Some(task_ids) = map.remove(runtime_name) else {
        return Vec::new();
    };
    task_ids.into_iter().collect()
}

fn cancel_runtime_tasks(runtime: &AsyncHostRuntime, task_ids: &[u64]) {
    for task_id in task_ids {
        let _ = runtime.cancel(*task_id);
    }
}

fn adapt_v2_bundle_source(bundle_js: &str) -> Cow<'_, str> {
    if bundle_js.contains("__zyperV2Compat") {
        Cow::Borrowed(bundle_js)
    } else {
        Cow::Owned(format!("{bundle_js}{V2_PLUGIN_COMPAT_SHIM}"))
    }
}

async fn load_bundle_inner(runtime: &AsyncHostRuntime, name: &str, bundle_js: &str) -> Result<()> {
    let adapted_bundle = adapt_v2_bundle_source(bundle_js);
    let bundle_js = adapted_bundle.as_ref();
    let source_hash = rquickjs_playground::bytecode::source_fingerprint(bundle_js);

    let cached_blob = {
        let cache = qjs_bytecode_cache().read().await;
        cache.get(&source_hash).cloned()
    };

    let blob = if let Some(blob) = cached_blob {
        Some(blob)
    } else {
        let disk_blob = read_persistent_bytecode(source_hash).await;
        if let Some(blob) = disk_blob.as_ref() {
            let mut cache = qjs_bytecode_cache().write().await;
            cache.insert(source_hash, blob.clone());
        }
        disk_blob
    };

    if let Some(blob) = blob {
        match rquickjs_playground::bytecode::load_bundle(
            runtime,
            name,
            bundle_js,
            QJS_PERSISTENT_BYTECODE_VERSION,
            &blob,
        )
        .await
        {
            Ok(()) => return Ok(()),
            Err(error) => {
                tracing::warn!("QJS 字节码加载失败，回退重新编译: {error}");
            }
        }
    }

    match rquickjs_playground::bytecode::compile_bundle(
        name,
        bundle_js,
        QJS_PERSISTENT_BYTECODE_VERSION,
    )
    .await
    {
        Ok(blob) => {
            {
                let mut cache = qjs_bytecode_cache().write().await;
                cache.insert(source_hash, blob.clone());
            }
            write_persistent_bytecode(source_hash, &blob).await;
            match rquickjs_playground::bytecode::load_bundle(
                runtime,
                name,
                bundle_js,
                QJS_PERSISTENT_BYTECODE_VERSION,
                &blob,
            )
            .await
            {
                Ok(()) => return Ok(()),
                Err(error) => {
                    tracing::warn!("QJS 新编译字节码加载失败，回退源码加载: {error}");
                }
            }
        }
        Err(error) => {
            tracing::warn!("QJS 字节码编译失败，回退源码加载: {error}");
        }
    }

    runtime
        .bundle_load(name, bundle_js)
        .await
        .map_err(|err| anyhow!("加载 QJS bundle 失败: {err}"))
}

async fn replace_bundle_inner(
    runtime: &AsyncHostRuntime,
    name: &str,
    bundle_js: &str,
) -> Result<()> {
    let names = runtime
        .bundle_list()
        .await
        .map_err(|err| anyhow!("读取 bundle 列表失败: {err}"))?;

    for existing in names {
        if existing != name {
            runtime
                .bundle_unload(&existing)
                .await
                .map_err(|err| anyhow!("卸载旧 bundle 失败({existing}): {err}"))?;
        }
    }

    load_bundle_inner(runtime, name, bundle_js).await?;
    initialize_bundle_inner(runtime, name).await;
    Ok(())
}

async fn initialize_bundle_inner(runtime: &AsyncHostRuntime, name: &str) {
    match runtime
        .bundle_call(name, "init", &Value::Array(Vec::new()))
        .await
    {
        Ok(_) => tracing::info!("QJS bundle 初始化完成: {name}"),
        Err(error) => {
            let message = error.to_string();
            if message.contains("not a function") || message.contains("not found") {
                tracing::debug!("QJS bundle 未提供 init，跳过初始化: {name}");
            } else {
                tracing::warn!("QJS bundle init 失败，后续请求将使用内置自愈逻辑: {error}");
            }
        }
    }
}

async fn call_loaded_bundle_inner(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    name: &str,
    fn_path: &str,
    args: &Value,
) -> Result<Value> {
    let handle = runtime
        .bundle_call_start(name, fn_path, args)
        .await
        .map_err(|err| anyhow!(err))?;

    let task_id = handle.id();
    insert_runtime_task_id(runtime_name, task_id).await;

    let raw = handle.wait_async().await;
    remove_runtime_task_id(runtime_name, task_id).await;

    let raw = match raw {
        Ok(raw) => raw,
        Err(err) => {
            let message = err.to_string();
            if is_cancelled_error_text(&message) {
                tracing::info!("QJS 任务被取消(等待结果): {message}");
                return Err(anyhow!(QJS_RUNTIME_CANCELLED_ERROR_CODE));
            }
            return Err(anyhow!(err));
        }
    };
    parse_ok_json_payload(&raw)
}

async fn call_current_bundle_inner(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    fn_path: &str,
    args: &Value,
) -> Result<Value> {
    let Some(name) = current_bundle_name(runtime).await? else {
        return Err(anyhow!(
            "当前 runtime 未加载 bundle，请先调用 qjs_replace_bundle"
        ));
    };
    call_loaded_bundle_inner(runtime_name, runtime, &name, fn_path, args).await
}

async fn call_bundle_once_inner(
    runtime: &AsyncHostRuntime,
    bundle_js: &str,
    fn_path: &str,
    args: &Value,
) -> Result<Value> {
    let adapted_bundle = adapt_v2_bundle_source(bundle_js);
    runtime
        .bundle_call_once(adapted_bundle.as_ref(), fn_path, args)
        .await
        .map_err(|err| anyhow!(err))
}

async fn call_loaded_bundle_bytes_inner(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    name: &str,
    fn_path: &str,
    args: &Value,
) -> Result<Vec<u8>> {
    let handle = runtime
        .bundle_call_start(name, fn_path, args)
        .await
        .map_err(|err| anyhow!(err))?;

    let task_id = handle.id();
    insert_runtime_task_id(runtime_name, task_id).await;
    let result = handle.wait_bytes_async().await;
    remove_runtime_task_id(runtime_name, task_id).await;

    result.map_err(|err| {
        let message = err.to_string();
        if is_cancelled_error_text(&message) {
            anyhow!(QJS_RUNTIME_CANCELLED_ERROR_CODE)
        } else {
            anyhow!(err)
        }
    })
}

async fn call_current_bundle_bytes_inner(
    runtime_name: &str,
    runtime: &AsyncHostRuntime,
    fn_path: &str,
    args: &Value,
) -> Result<Vec<u8>> {
    let Some(name) = current_bundle_name(runtime).await? else {
        return Err(anyhow!(
            "当前 runtime 未加载 bundle，请先调用 qjs_replace_bundle"
        ));
    };
    call_loaded_bundle_bytes_inner(runtime_name, runtime, &name, fn_path, args).await
}

fn parse_call_input(fn_path: &str, args_json: &str) -> Result<Value> {
    if fn_path.trim().is_empty() {
        return Err(anyhow!("fn_path 不能为空"));
    }
    parse_args_array(args_json)
}

async fn call_current_bundle_by_json(
    runtime_name: &str,
    fn_path: &str,
    args_json: &str,
) -> Result<Value> {
    let runtime = qjs_runtime(runtime_name).await?;
    let args = parse_call_input(fn_path, args_json)?;
    call_current_bundle_inner(runtime_name, &runtime, fn_path, &args).await
}

async fn call_bundle_once_by_json(
    runtime_name: &str,
    bundle_js: &str,
    fn_path: &str,
    args_json: &str,
) -> Result<Value> {
    if bundle_js.trim().is_empty() {
        return Err(anyhow!("bundle_js 不能为空"));
    }

    let runtime = qjs_runtime(runtime_name).await?;
    let args = parse_call_input(fn_path, args_json)?;
    call_bundle_once_inner(&runtime, bundle_js, fn_path, &args).await
}

async fn current_bundle_name(runtime: &AsyncHostRuntime) -> Result<Option<String>> {
    let mut names = runtime
        .bundle_list()
        .await
        .map_err(|err| anyhow!("读取 bundle 列表失败: {err}"))?;
    if names.is_empty() {
        return Ok(None);
    }
    Ok(Some(names.swap_remove(0)))
}

#[frb]
pub async fn qjs_replace_bundle(
    runtime_name: String,
    bundle_name: String,
    bundle_js: String,
) -> Result<()> {
    let runtime = qjs_runtime(&runtime_name).await?;
    replace_bundle_inner(&runtime, &bundle_name, &bundle_js).await
}

#[frb]
pub async fn qjs_call(runtime_name: String, fn_path: String, args_json: String) -> Result<String> {
    let data = call_current_bundle_by_json(&runtime_name, &fn_path, &args_json).await?;
    serde_json::to_string(&data).context("序列化调用结果失败")
}

#[frb]
pub async fn qjs_call_once(
    runtime_name: String,
    bundle_js: String,
    fn_path: String,
    args_json: String,
) -> Result<String> {
    let data = call_bundle_once_by_json(&runtime_name, &bundle_js, &fn_path, &args_json).await?;
    serde_json::to_string(&data).context("序列化一次性调用结果失败")
}

#[frb]
pub async fn qjs_clear_bundle(runtime_name: String) -> Result<bool> {
    let runtime = qjs_runtime(&runtime_name).await?;
    let Some(name) = current_bundle_name(&runtime).await? else {
        return Ok(false);
    };
    runtime
        .bundle_unload(&name)
        .await
        .map_err(|err| anyhow!("清空当前 bundle 失败: {err}"))
}

#[frb]
pub async fn qjs_current_bundle(runtime_name: String) -> Result<String> {
    let runtime = qjs_runtime(&runtime_name).await?;
    let current = current_bundle_name(&runtime).await?;
    serde_json::to_string(&current).context("序列化当前 bundle 信息失败")
}

#[frb]
pub async fn qjs_drop_runtime(runtime_name: String) -> Result<bool> {
    if runtime_name.trim().is_empty() {
        return Err(anyhow!("runtime_name 不能为空"));
    }

    let _init_guard = qjs_runtime_init_lock().lock().await;

    let mut map = qjs_runtime_map().write().await;
    let runtime = map.remove(&runtime_name);
    drop(map);

    let task_ids = take_runtime_task_ids(&runtime_name).await;
    if let Some(runtime) = runtime.as_deref() {
        if !task_ids.is_empty() {
            tracing::info!(
                "销毁 qjs 实例并取消任务: runtime={}, task_count={}",
                runtime_name,
                task_ids.len()
            );
        }
        cancel_runtime_tasks(runtime, &task_ids);
    }

    Ok(runtime.is_some())
}

#[frb]
pub async fn qjs_fetch_image_bytes(
    runtime_name: String,
    fn_path: String,
    args_json: String,
) -> Result<Vec<u8>> {
    let runtime = qjs_runtime(&runtime_name).await?;
    let args = parse_call_input(&fn_path, &args_json)?;
    call_current_bundle_bytes_inner(&runtime_name, &runtime, &fn_path, &args).await
}

#[frb]
pub async fn qjs_fetch_image_bytes_once(
    runtime_name: String,
    bundle_js: String,
    fn_path: String,
    args_json: String,
) -> Result<Vec<u8>> {
    if bundle_js.trim().is_empty() {
        return Err(anyhow!("bundle_js 不能为空"));
    }
    let runtime = qjs_runtime(&runtime_name).await?;
    let args = parse_call_input(&fn_path, &args_json)?;
    let adapted_bundle = adapt_v2_bundle_source(&bundle_js);
    runtime
        .bundle_call_once_bytes(adapted_bundle.as_ref(), &fn_path, &args)
        .await
        .map_err(|err| anyhow!(err))
}

#[frb]
pub fn set_http_proxy(proxy: String) -> Result<()> {
    configure_http_client(HttpClientConfig {
        use_http_proxy: true,
        use_socks5_proxy: false,
        http_proxy: Some(proxy),
        socks5_proxy: None,
        disable_tls_verify: true,
        ..HttpClientConfig::default()
    })
    .map_err(|err| anyhow!("设置 http 代理失败: {err}"))
}

#[frb]
pub fn set_socks5_proxy(proxy: String) -> Result<()> {
    configure_http_client(HttpClientConfig {
        use_http_proxy: false,
        use_socks5_proxy: true,
        http_proxy: None,
        socks5_proxy: Some(proxy),
        disable_tls_verify: false,
        ..HttpClientConfig::default()
    })
    .map_err(|err| anyhow!("设置 socks5 代理失败: {err}"))
}

#[frb(sync)]
pub fn set_qjs_error_stack_enabled(enabled: bool) -> Result<()> {
    configure_js_error_stack(enabled);
    Ok(())
}

#[frb]
pub fn register_load_plugin_config(
    dart_callback: impl Fn(String, String, String) -> DartFnFuture<String> + Send + Sync + 'static,
) -> Result<()> {
    let callback: PersistentCallback = Arc::new(dart_callback);
    register_load_plugin_config_handler(move |name, key, value| {
        run_dart_callback_blocking(Arc::clone(&callback), name, key, value)
            .map_err(|err| anyhow!(err.to_string()))
    });
    Ok(())
}

#[frb]
pub fn register_save_plugin_config(
    dart_callback: impl Fn(String, String, String) -> DartFnFuture<String> + Send + Sync + 'static,
) -> Result<()> {
    let callback: PersistentCallback = Arc::new(dart_callback);
    register_save_plugin_config_handler(move |name, key, value| {
        run_dart_callback_blocking(Arc::clone(&callback), name, key, value)
            .map_err(|err| anyhow!(err.to_string()))
    });
    Ok(())
}

fn run_dart_callback_blocking(
    callback: PersistentCallback,
    name: String,
    key: String,
    value: String,
) -> Result<String> {
    let rt = dart_callback_runtime()?;
    let guard = rt
        .lock()
        .map_err(|_| anyhow!("dart callback runtime 锁已损坏"))?;
    let out = guard.block_on(callback(name, key, value));
    Ok(out)
}

#[frb(sync)]
pub fn set_log_http_forward(url: String) -> Result<()> {
    configure_log_http_endpoint(Some(url));
    Ok(())
}

#[frb(sync)]
pub fn get_js_bundle(name: String) -> Result<String> {
    match name.as_str() {
        "bikaComic" => Ok(BIKA_JS_BUNDLE.to_string()),
        "jmComic" => Ok(JM_JS_BUNDLE.to_string()),
        _ => Ok("".to_string()),
    }
}

#[frb]
pub async fn init_qjs_runtime(name: String) -> Result<()> {
    let _runtime = qjs_runtime(&name).await?;
    Ok(())
}

#[frb]
pub async fn init_qjs_runtime_with_bundle(
    runtime_name: String,
    bundle_name: String,
    bundle_js: String,
) -> Result<()> {
    create_qjs_runtime_with_bundle(&runtime_name, &bundle_name, &bundle_js).await
}
