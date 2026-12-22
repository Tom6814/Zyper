import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/util/manage_cache.dart';

void main() {
  test('trimCacheToLimit deletes oldest files until target size', () async {
    final directory = await Directory.systemTemp.createTemp('cache_trim_test');
    addTearDown(() => directory.delete(recursive: true));

    final oldest = File('${directory.path}/oldest.bin');
    final middle = File('${directory.path}/middle.bin');
    final newest = File('${directory.path}/newest.bin');
    await oldest.writeAsBytes(List.filled(4096, 1));
    await middle.writeAsBytes(List.filled(4096, 2));
    await newest.writeAsBytes(List.filled(4096, 3));
    await oldest.setLastModified(DateTime(2020));
    await middle.setLastModified(DateTime(2021));
    await newest.setLastModified(DateTime(2022));

    final remaining = await trimCacheToLimit(
      directory.path,
      maxSize: 8192,
      targetRatio: 0.5,
    );

    expect(remaining, lessThanOrEqualTo(4096));
    expect(await oldest.exists(), isFalse);
    expect(await middle.exists(), isFalse);
    expect(await newest.exists(), isTrue);
  });
}
