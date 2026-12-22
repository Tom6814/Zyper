import 'dart:ui';

import 'package:flutter/widgets.dart';

const bool _forceWatchMode = bool.fromEnvironment(
  'watch_mode',
  defaultValue: false,
);
const bool _forcePhoneMode = bool.fromEnvironment(
  'phone_mode',
  defaultValue: false,
);

/// 面向 408×502 这类普通 Android 手表的启发式检测。
///
/// 普通 Android 手表没有 Wear OS 的 hardware feature，可可靠利用的信息只有
/// 极小的物理分辨率与逻辑宽度。保留了 dart-define 覆盖入口：
/// `--dart-define=watch_mode=true` / `--dart-define=phone_mode=true`。
bool isWatchWithOutContext() {
  if (_forceWatchMode) return true;
  if (_forcePhoneMode) return false;

  final view = PlatformDispatcher.instance.implicitView;
  if (view == null) return false;
  final physical = view.physicalSize;
  if (physical.width <= 0 || physical.height <= 0) return false;

  final logicalShortest = physical.shortestSide / view.devicePixelRatio;
  return physical.shortestSide <= 620 && logicalShortest <= 360;
}

bool isWatch(BuildContext context) {
  if (_forceWatchMode) return true;
  if (_forcePhoneMode) return false;

  final size = MediaQuery.sizeOf(context);
  final logicalShortest = size.shortestSide;
  final physicalShortest =
      logicalShortest * MediaQuery.devicePixelRatioOf(context);
  return physicalShortest <= 620 && logicalShortest <= 360;
}

EdgeInsets watchContentPadding(BuildContext context) {
  if (!isWatch(context)) return EdgeInsets.zero;
  return const EdgeInsets.symmetric(horizontal: 10, vertical: 6);
}

double watchHorizontalPadding(BuildContext context) {
  return isWatch(context) ? 10 : 0;
}
