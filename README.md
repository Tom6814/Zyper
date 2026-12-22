# Zyper

Zyper 是从 Breeze v2.13.7 衍生出的独立漫画阅读产品线，当前优先面向普通 Android 手表，同时保留既有 Flutter 跨平台代码基础。

## 当前产品方向

- **手表优先**：针对 408×502 一类方形 Android 手表优化导航、详情页、书架与阅读器。
- **极高兼容性**：支持 Android 7.0（API 24）及以上，提供 `armeabi-v7a` 与 `arm64-v8a` 分包。
- **极致性能**：插件运行时采用 QuickJS，并加入持久化字节码缓存、按需初始化、Rust release 瘦 LTO 优化。
- **极低占用**：手表模式压缩图片内存缓存、降低图片解码采样、限制在线磁盘缓存并降低后台任务与下载并发。

## 构建

```bash
flutter pub get
flutter build apk --release --split-per-abi \
  --target-platform=android-arm,android-arm64 \
  --dart-define=sentry_dsn=
```

需要 Flutter 3.42 beta、JDK 21 与 Android NDK 29。仓库级 Devin 环境快照已包含这些工具链。

手表 UI 静态 Web 预览（不含真实图源数据）：

```bash
flutter build web --release --target=lib/web_preview.dart --dart-define=watch_mode=true
```

## 与 Breeze 的关系

Zyper 使用 Breeze v2.13.7 作为初始技术基线，但产品名称、Android applicationId、品牌资源、更新仓库与后续版本线均已独立。原项目版权与许可证义务继续保留；插件协议与图源能力来自原插件运行时体系。

首个独立版本线从 `1.0.0+1` 开始，不延续 Breeze 的版本号或发布渠道。
