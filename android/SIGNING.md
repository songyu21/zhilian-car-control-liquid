# Android 发布签名

当前手机版包名：`cn.wfsever.cherycontrol`（2026-11-30 用户要求变更；历史包名 `io.github.cherycontrol`）。从 0.1.2 / versionCode 3 起使用固定自有发布密钥。后续发布必须继续使用此密钥，禁止覆盖或重新生成；每次发布递增 versionCode。

## 本机私有存储

- 密钥：`/Users/YOUR_USER/.android/chery-control-release/chery-control-release.p12`
- 密码与别名配置：`/Users/YOUR_USER/.android/chery-control-release/signing.properties`
- 第二份本机备份：`/Users/YOUR_USER/.codex/backups/chery-control-signing/`

目录权限 700，密钥与配置文件权限 600。密码不写入仓库或构建命令；Gradle 从私有配置读取。两份均在同一台 Mac，建议另外保存一份加密离线备份，以防磁盘损坏。不要将私钥或密码上传至源码仓库或分发给 APK 使用者。

## 后续构建

配置 JDK 17 和 Android SDK 35，在 `android` 目录执行：

```sh
./gradlew :app:assembleRelease :app:testReleaseUnitTest :chery-sdk:testReleaseUnitTest :app:lintRelease
```

输出：`app/build/outputs/apk/release/app-release.apk`。release 明确关闭调试，固定引用 release signingConfig；缺少密钥或密码时签名验证失败，不会回退调试签名。

其他电脑可用 `CHERY_SIGNING_PROPERTIES` 环境变量或 `-PcherySigningProperties=/私有路径/signing.properties` 指定配置。迁移时安全复制密钥和配置，将配置中的 storeFile 改为新的密钥绝对路径，并保留密码和别名。

## 首次从测试版切换

此前 debug APK 与正式版证书不同，无法直接覆盖安装。先查询完所有待确认车辆指令，再卸载测试版，安装正式版并重新登录。卸载会删除本地会话、偏好和待确认票据。后续相同发布签名、包名且 versionCode 更高的正式版可覆盖更新。

## 当前证书与验证

证书 SHA-256：`7baf0598f5436fc71dfb31109b7eb2d598c53352b39f94ee41240851cf4c7fd5`。

公钥证书已导出到 `../dist/CheryControl-release-certificate.pem`，可公开分发，不含私钥。0.1.2 正式 APK 已验证 v2 签名、签名证书与私有密钥匹配、非 debuggable；21 项 release 离线测试通过，Lint 0 错误 / 10 警告。未进行真机安装验收或实车测试。

历史 0.1.3 的安卓 versionCode 为 1000001；后续保留已安装包的编号连续性。发布前只比较同平台、同渠道版本，禁止重置、跨平台取号或额外增加平台偏移；不再要求百万号段。安卓与 iOS 更新参数隔离，见 `UPDATES.md`。固定发布密钥不变。

0.1.4 / build 1000002 已使用同一证书发布；公开下载已回读验签。后续仍沿用原密钥，递增构建号。

## 手机包名变更

新包与历史包是独立 Android 应用，不能覆盖升级。新安装需要重新登录、重新添加桌面组件；不读取旧包私有数据，不丢弃或修改旧包待确认指令。原签名密钥继续沿用。Kotlin namespace/类名保持旧值以兼容共享源码，APK applicationId 和 ContentProvider authorities 已使用新包名。Wear 应用包名本次不变。
