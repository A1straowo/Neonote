# Android 启动页卡住问题分析与修复

## 现象

安装 1.0.6 后应用停留在 Android 原生启动页，Flutter 首页没有出现。

## 已确认的构建风险

对 `release/Neonote-1.0.6-arm64-v8a.apk` 和官方 1.0.5 APK 做只读检查：

| APK | 内置 Dart 引擎 |
|---|---|
| 官方 1.0.5（可正常启动） | `3.13.4 (stable)` |
| 目录中的 1.0.6 | `3.9.2 (stable)` |

目录中的 1.0.6 明显使用了较旧的 Flutter engine 构建，而当前源码和
`.dart_tool/version` 要求 Flutter `3.47.5`。在 Android 17 / API 37 上，
旧 engine 可能在创建首帧时卡住，表现为一直停在启动页。

因此发布前必须重新构建，不能继续分发现有 `release/` APK。构建前执行：

```bash
flutter --version   # 必须显示 3.47.5，Dart 3.13.4
flutter clean
flutter pub get
flutter build apk --release --split-per-abi
```

## 启动流程加固

`lib/main.dart` 原先在 `runApp` 之前无限等待：

```dart
await Hive.initFlutter();
await Hive.openBox(themeBox);
```

Android 上 `Hive.initFlutter()` 会经过 path_provider/JNI。如果该平台调用
卡住，Dart 永远不会执行 `runApp`，Android 就会一直显示原生启动页。

现在启动流程改为：

1. 通过原生 `neonote/app_info` 通道的 `getHiveDirectory` 获取
   `filesDir/flutter`，直接初始化 Hive，绕开 path_provider/JNI；
2. 所有阶段都带超时；
3. 原生路径失败时回退到 `Hive.initFlutter()`；
4. 仍失败时使用内存 Hive box，保证至少能进入应用；
5. 存储彻底不可用时显示明确的错误页，而不是永远停在启动页。

对应原生代码位于：

```text
android/app/src/main/kotlin/io/aistra/neonote/note/MainActivity.kt
```

## 构建工具链约束

`pubspec.yaml` 已增加：

```yaml
environment:
  sdk: ^3.13.4
  flutter: ">=3.47.5"
```

使用旧 Flutter/Dart SDK 时 `flutter pub get` 会直接失败，避免再次生成带旧
engine 的 APK。

## APK 验收

```bash
tool/verify_release_apk.sh build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

脚本会检查：

- `versionCode >= 4007`；
- APK 签名有效；
- `libflutter.so` 内为 Dart `3.13.4`，防止混入旧 Flutter 缓存。

> 注意：由于此前 1.0.5 与 1.0.6 的签名证书不同，仍需先备份数据并卸载旧版
> 一次，之后统一使用同一个 release keystore 覆盖升级。
