pub mod bytecode;
pub mod global_runtime;
pub mod host_runtime;
#[cfg(feature = "plugin-html")]
pub mod html;
pub mod i18n;
#[cfg(feature = "plugin-regex")]
pub mod regex;
#[cfg(feature = "source-maps")]
pub mod source_map;
pub mod web_runtime;
#[cfg(feature = "plugin-xml")]
pub mod xml;

pub use global_runtime::{global_handle, global_runtime};
pub use i18n::{DEFAULT_LOCALE, SUPPORTED_LOCALES, current_locale, set_locale, tr, tr_args};

pub use host_runtime::{
    AsyncHostRuntime, AsyncHostRuntimeBuilder, RuntimeJsonTaskHandle, RuntimeTaskHandle,
    RuntimeTaskStats, configure_js_error_stack, js_error_stack_enabled,
};
pub use web_runtime::{
    BridgeRuntimeConfig, BuildHttpClientOptions, HttpClientConfig, WebRuntimeOptions,
    build_http_client, build_http_client_ex, configure_bridge_runtime, configure_http_client,
    configure_log_http_endpoint, configure_native_buffer_gc_ttl_seconds,
    current_bridge_runtime_config, current_http_client_config, current_log_http_endpoint,
    current_native_buffer_gc_ttl_seconds, forward_log_line, is_http_requests_blocked,
    polyfill_script, register_bridge_route_async_handler, register_bridge_route_blocking_handler,
    register_bridge_route_sync_handler, set_http_requests_blocked, unregister_bridge_route_handler,
    wrap_http_client,
};

#[cfg(test)]
mod tests;

/// v2 宿主使用的插件配置桥兼容层。
///
/// v3 已改为通用 bridge route，但旧插件仍调用 `save_plugin_config` /
/// `load_plugin_config` 并期望返回 JSON 字符串。这里保留旧注册 API，把
/// 调用转发到通用路由系统。
pub fn register_save_plugin_config_handler<F>(handler: F)
where
    F: Fn(String, String, String) -> anyhow::Result<String> + Send + Sync + 'static,
{
    let handler = std::sync::Arc::new(handler);
    let _ = register_bridge_route_blocking_handler("save_plugin_config", move |runtime, args| {
        let key = args
            .first()
            .and_then(serde_json::Value::as_str)
            .ok_or_else(|| anyhow::anyhow!("save_plugin_config 参数无效: 缺少 key"))?
            .to_string();
        let value = args
            .get(1)
            .and_then(serde_json::Value::as_str)
            .ok_or_else(|| anyhow::anyhow!("save_plugin_config 参数无效: 缺少 value"))?
            .to_string();
        let result = handler(runtime, key, value)?;
        Ok(serde_json::Value::String(result))
    });
}

pub fn register_load_plugin_config_handler<F>(handler: F)
where
    F: Fn(String, String, String) -> anyhow::Result<String> + Send + Sync + 'static,
{
    let handler = std::sync::Arc::new(handler);
    let _ = register_bridge_route_blocking_handler("load_plugin_config", move |runtime, args| {
        let key = args
            .first()
            .and_then(serde_json::Value::as_str)
            .ok_or_else(|| anyhow::anyhow!("load_plugin_config 参数无效: 缺少 key"))?
            .to_string();
        let fallback = args
            .get(1)
            .and_then(serde_json::Value::as_str)
            .ok_or_else(|| anyhow::anyhow!("load_plugin_config 参数无效: 缺少 fallback"))?
            .to_string();
        let result = handler(runtime, key, fallback)?;
        Ok(serde_json::Value::String(result))
    });
}
