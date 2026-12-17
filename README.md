# 智联车控 · 液态玻璃控车版（iOS）

> 本仓库是「智联车控」的 **iOS 液态玻璃控车首页** 分支版本（0.6.3），与经典云端车控版 [`songyu21/zhilian-car-control`](https://github.com/songyu21/zhilian-car-control) 是两个独立项目。
> 主要变化：进入即控车页、车辆/我的 底部液态玻璃导航、右上角 iOS 蓝牙标识、车模车牌自定义、浅色/深色/跟随系统、蓝牙靠近自动解锁 / 远离自动上锁。
> 仓库只包含源码，不提供 ipa 安装包；不包含任何个人数据。

# 智联车控（开源云端版）

原生 iOS、Android、HarmonyOS 车控客户端及 Home Assistant 示例。独立导出，包含可选蓝牙钥匙源码；不包含原项目历史、厂商二进制、个人车辆授权材料或服务器管理工具。

## iOS

需要 macOS、Xcode 和 iOS 17+。打开 `CheryControl.xcodeproj`，选择 CheryControl Scheme，在 Signing & Capabilities 中设置自己的开发团队和唯一 Bundle ID 后运行。未签名包需自行签名安装。

命令行检查：`swift test`。SDK 位于 `sdk/chery-vehicle-sdk`，基于公开上游版本，保留 App 所需的小程序登录兼容补丁。许可证见 SDK 的 LICENSE。

面容二次验证默认开启，取消验证不发送指令。车辆状态缓存仅供展示，不代表实时状态。诊断日志可能包含账号和车辆隐私，分享前应脱敏。

## Android

需要 JDK 17、Android SDK 35。进入 android 目录执行 `./gradlew :app:assembleDebug`。正式签名请使用自己的本机/CI 配置，不包含开发者证书。地图功能需配置自己的地图 Key。

## HarmonyOS

使用 DevEco Studio 打开 harmony，安装 ohpm 依赖并配置自己的签名；本仓库不包含签名凭据。

## 范围与验证

iOS 云端协议核心测试与模拟器编译进行独立验证。Android、HarmonyOS 和 Home Assistant 源码一并提供，其设备安装和真实车辆操作需自行验证。开源整理与离线测试不会操作真实车辆。

非官方独立项目，使用者须拥有对应账号和车辆授权。软件免费，MIT 许可证。

## 蓝牙钥匙源码

见 [详细实现与接入说明](docs/BLUETOOTH_KEY.md)。无需开发者云端授权码，使用本地配置；官方车辆授权和车端认证仍保留。厂商二进制须自行合法取得，自研协议路径仍有车型/设备兼容边界。
