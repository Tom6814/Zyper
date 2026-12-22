import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zephyr/config/global/global_setting.dart';
import 'package:zephyr/main.dart';
import 'package:zephyr/util/device_watch.dart';
import 'package:zephyr/util/get_path.dart';

Future<void> manageCacheSize(BuildContext context) async {
  final String cachePath = await getCachePath();
  final int maxSize = isWatchWithOutContext()
      ? 150 * 1024 * 1024
      : 1 * 1024 * 1024 * 1024;
  int totalSize = 0;

  try {
    final directory = Directory(cachePath);
    if (!await directory.exists()) return;

    await for (final entity in directory.list(recursive: true)) {
      final bool isSentryFile = entity.path
          .split(Platform.pathSeparator)
          .contains('sentry');

      if (entity is File && !isSentryFile) {
        try {
          totalSize += await entity.length();
          if (totalSize >= maxSize) break;
        } on FileSystemException {
          continue;
        }
      }
    }
  } catch (e) {
    logger.e('Error calculating cache size: $e');
  }

  if (!context.mounted) return;
  final settinCubit = context.read<GlobalSettingCubit>();

  if (totalSize >= maxSize) {
    totalSize = await trimCacheToLimit(cachePath, maxSize: maxSize);
  }

  logger.d(
    'Current cache size (excluding Sentry): ${totalSize / (1024 * 1024)} MB',
  );
  settinCubit.updateState((current) => current.copyWith(needCleanCache: false));
}

int cacheSizeLimitBytes() {
  return isWatchWithOutContext() ? 150 * 1024 * 1024 : 1024 * 1024 * 1024;
}

/// 按写入时间从旧到新修剪图片缓存，避免手表上采用“超限后整包清空”的策略。
/// 返回修剪后的估算总大小。
Future<int> trimCacheToLimit(
  String cachePath, {
  int? maxSize,
  double targetRatio = 0.7,
}) async {
  final limit = maxSize ?? cacheSizeLimitBytes();
  final files = <({File file, int size, DateTime modified})>[];
  var totalSize = 0;

  try {
    final directory = Directory(cachePath);
    if (!await directory.exists()) return 0;

    await for (final entity in directory.list(recursive: true)) {
      final isSentryFile = entity.path
          .split(Platform.pathSeparator)
          .contains('sentry');
      if (entity is! File || isSentryFile) continue;

      try {
        final stat = await entity.stat();
        if (stat.type != FileSystemEntityType.file) continue;
        totalSize += stat.size;
        files.add((file: entity, size: stat.size, modified: stat.modified));
      } on FileSystemException {
        continue;
      }
    }

    if (totalSize <= limit) return totalSize;

    files.sort((a, b) => a.modified.compareTo(b.modified));
    final targetSize = (limit * targetRatio).round();
    for (final entry in files) {
      if (totalSize <= targetSize) break;
      try {
        await entry.file.delete();
        totalSize -= entry.size;
      } on FileSystemException {
        continue;
      }
    }

    // 清理被删空的章节/图源目录，避免长期累积大量空目录。
    await for (final entity in directory.list(recursive: true)) {
      if (entity is! Directory) continue;
      try {
        if (await entity.list().isEmpty) {
          await entity.delete();
        }
      } on FileSystemException {
        continue;
      }
    }
  } catch (e) {
    logger.e('修剪图片缓存失败: $e');
  }

  return totalSize;
}

Future<void> clearCache(String cachePath) async {
  try {
    final directory = Directory(cachePath);
    if (!await directory.exists()) return;

    // 2. 清理时不能直接 delete(recursive: true)，否则 sentry 文件夹也会被删
    // 我们需要遍历并删除非 sentry 的内容
    final List<FileSystemEntity> entities = directory.listSync(
      recursive: false,
    );

    for (var entity in entities) {
      final String name = entity.path.split(Platform.pathSeparator).last;
      if (name != 'sentry') {
        // 删除文件或文件夹（递归）
        await entity.delete(recursive: true);
      }
    }
    logger.d('Cache cleared successfully (Sentry folder preserved).');
  } catch (e) {
    logger.e('Error clearing cache: $e');
  }
}
