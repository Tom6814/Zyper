// 一些工具函数
import 'dart:convert';

import 'package:zephyr/main.dart';
import 'package:zephyr/object_box/model.dart';
import 'package:zephyr/object_box/objectbox.g.dart';
import 'package:zephyr/src/rust/api/qjs.dart';
import 'package:zephyr/src/rust/api/simple.dart';

// 用来简化调用，将繁体中文转换为简体中文
String t2s(String text) {
  return traditionalToSimplified(text: text);
}

dynamic _decodePluginConfigValue(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return input;
  try {
    return jsonDecode(trimmed);
  } catch (_) {
    return input;
  }
}

String onSavePluginConfig(String name, String key, String value) {
  final box = objectbox.pluginConfigBox;

  // 新版插件按 v3 语义传 JSON 字符串；这里解析后按类型保存，
  // 避免 token 等字符串被二次 JSON 编码。
  return objectbox.store.runInTransaction(TxMode.write, () {
    var entity = box.query(PluginConfig_.name.equals(name)).build().findFirst();
    final decodedValue = _decodePluginConfigValue(value);

    if (entity == null) {
      var data = <String, dynamic>{if (key.isNotEmpty) key: decodedValue};
      entity = PluginConfig(name: name, data: data);
    } else if (key.isNotEmpty) {
      var data = Map<String, dynamic>.from(entity.data ?? <String, dynamic>{});
      data[key] = decodedValue;
      entity.data = data;
    }

    box.put(entity);
    return '{"ok":true}';
  });
}

String onLoadPluginConfig(String name, String key, String fallback) {
  final box = objectbox.pluginConfigBox;

  return objectbox.store.runInTransaction(TxMode.read, () {
    final entity = box
        .query(PluginConfig_.name.equals(name))
        .build()
        .findFirst();

    final data = entity?.data ?? <String, dynamic>{};
    final dynamic value = key.isEmpty
        ? data
        : data.containsKey(key)
        ? data[key]
        : _decodePluginConfigValue(fallback);

    return jsonEncode({'ok': true, 'value': value});
  });
}

Future<void> registerPersistentCallbacks() async {
  await registerSavePluginConfig(
    dartCallback: (name, key, value) => onSavePluginConfig(name, key, value),
  );

  await registerLoadPluginConfig(
    dartCallback: (name, key, value) => onLoadPluginConfig(name, key, value),
  );
}
