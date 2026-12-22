import 'package:flutter/foundation.dart';
import 'package:zephyr/src/rust/api/qjs.dart';

final Map<String, Future<void>> _runtimeInitFutures = {};

/// 按需初始化内置插件运行时，避免手表启动时同时创建两个常驻 QuickJS 实例。
Future<void> ensureBuiltInQjsRuntime(String runtimeName) {
  if (kDebugMode) return Future.value();

  final bundleName = switch (runtimeName) {
    'bikaComic' => 'bikaComic',
    'jmComic' => 'jmComic',
    _ => null,
  };
  if (bundleName == null) return Future.value();

  final future = _runtimeInitFutures.putIfAbsent(runtimeName, () {
    return initQjsRuntimeWithBundle(
      runtimeName: runtimeName,
      bundleName: bundleName,
      bundleJs: getJsBundle(name: bundleName),
    );
  });

  return future.catchError((Object error) {
    _runtimeInitFutures.remove(runtimeName);
    throw error;
  });
}
