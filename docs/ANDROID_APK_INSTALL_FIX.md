# Android APK 安装/运行问题修复说明

## 结论

当前 `release/` 中预构建的 1.0.6 APK **不是直接从本目录现有配置生成的可升级安装包**。
它在目标设备上无法覆盖安装，原因不是 Dart/Flutter 运行崩溃，而是 Android 安装器拒绝了更新：

1. **安装签名不同**
   - 设备上已安装的 1.0.5：`versionCode=4006`
   - `release/Neonote-1.0.6-*.apk`：`versionCode=2007`
   - 已安装 1.0.5 的签名证书 SHA-256：
     `13d4942279d11c3eba35afe450641808851c3e50c7b74f7fd8a6243adae9074e`
   - 现有 1.0.6 APK 的签名证书 SHA-256：
     `d5d81551f92a1010d95b2adc66068c69e72871ed9478f3f823690505c1231481`
2. **versionCode 回退**
   - Android 要求更新包的 `versionCode` 不低于已安装版本。`2007 < 4006`，
     即使签名一致也会被判定为降级安装。
3. **Debug 签名不稳定**
   - 原构建把 release 变体绑定到本机 `debug.keystore`。
   - 每台开发机和每个 GitHub Actions runner 的 debug key 都不同，因此每次
     发布出来的 APK 都无法覆盖上一次安装。

可以在设备上复现：

```text
安装失败，与已安装 APK 签名不一致！
```

## 已完成的修复

- `pubspec.yaml`：`version` 从 `1.0.6+2007` 改为 `1.0.6+4007`，
  确保高于最后发布的 4006。
- `android/app/build.gradle.kts`：
  - release 构建优先读取 `android/key.properties` 中的稳定 release keystore；
  - 未配置时仅回退到 debug key，并打印警告（该回退包不能用于发布/升级）。
- `.github/workflows/android-release.yml`：
  - 发布前强制注入 stable release keystore；
  - 校验 `versionCode > 4006`；
  - 缺少签名 secret 时直接失败，避免再次产出无法升级的 APK。
- `.gitignore`：忽略 `android/key.properties` 和项目内 keystore 文件。

## 当前设备的一次性处理

由于设备上旧版 APK 的私钥不在本项目中，无法用新密钥直接覆盖安装。
必须先备份数据，然后**卸载一次**旧版 Neonote，再安装重新构建的 1.0.6 APK。
这次迁移之后，只要以后都使用同一个 release keystore 签名，就可以正常覆盖升级。

> 卸载会删除应用私有目录中的本地笔记。请先通过应用内可用的导出/备份方式
> 保存数据，或使用文件管理器复制应用数据后再卸载。

## 配置稳定签名

```bash
keytool -genkeypair -v \
  -keystore android/neonote-release.jks \
  -alias neonote \
  -keyalg RSA -keysize 4096 -validity 10000

cp android/key.properties.example android/key.properties
# 编辑 android/key.properties，填入真实密码
```

`android/key.properties` 示例：

```properties
storeFile=neonote-release.jks
storePassword=change-me
keyAlias=neonote
keyPassword=change-me
```

把 keystore 保存到 GitHub Secrets 中，供发布工作流使用：

```text
ANDROID_KEYSTORE_BASE64   # base64 -w0 android/neonote-release.jks
ANDROID_KEYSTORE_PASSWORD
ANDROID_KEY_ALIAS
ANDROID_KEY_PASSWORD
```

不要把 `neonote-release.jks`、密码或 `key.properties` 提交到仓库。

## 重新构建并验证

```bash
flutter clean
flutter pub get
flutter build apk --release --split-per-abi
flutter build apk --release
```

验证版本号、签名与安装：

```bash
aapt dump badging build/app/outputs/flutter-apk/app-arm64-v8a-release.apk | head -1
apksigner verify --print-certs build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

应看到：

- `versionCode='4007'`（或之后更大的值）；
- 新 APK 与后续 APK 的签名证书 SHA-256 完全一致；
- 安装成功后能直接启动，且后续版本可使用 `adb install -r` 覆盖升级。

## 启动页卡住

如果安装成功后停在 Android 启动页，请继续查看
`docs/ANDROID_SPLASH_HANG_FIX.md`。现有预构建包混入了旧 Flutter engine，
必须用 Flutter 3.47.5 重新构建，并使用 `tool/verify_release_apk.sh` 验收。
