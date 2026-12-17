# 智联车控 · 液态玻璃控车版（iOS）

> 本仓库是「智联车控」的 **iOS 液态玻璃控车首页** 分支版本（0.6.4），与经典云端车控版 [`songyu21/zhilian-car-control`](https://github.com/songyu21/zhilian-car-control) 是两个独立项目。
> 主要变化：进入即控车页、车辆/我的 底部液态玻璃导航、右上角 iOS 蓝牙标识、车模车牌自定义、浅色/深色/跟随系统、蓝牙靠近自动解锁 / 远离自动上锁、Apple Watch 遥控蓝牙钥匙（手表 → 手机 → 车辆）。
> 仓库只包含源码，不提供 ipa 安装包；不包含任何个人数据。配置与安装见下方「配置说明」。

# 智联车控（开源云端版）

原生 iOS、Android、HarmonyOS 车控客户端及 Home Assistant 示例。独立导出，包含可选蓝牙钥匙源码；不包含原项目历史、厂商二进制、个人车辆授权材料或服务器管理工具。

## iOS

需要 macOS、Xcode 和 iOS 17+。打开 `CheryControl.xcodeproj`，选择 CheryControl Scheme，在 Signing & Capabilities 中设置自己的开发团队和唯一 Bundle ID 后运行。未签名包需自行签名安装。

命令行检查：`swift test`。SDK 位于 `sdk/chery-vehicle-sdk`，基于公开上游版本，保留 App 所需的小程序登录兼容补丁。许可证见 SDK 的 LICENSE。

面容二次验证默认开启，取消验证不发送指令。车辆状态缓存仅供展示，不代表实时状态。诊断日志可能包含账号和车辆隐私，分享前应脱敏。

## 配置说明

### 1. 构建

```bash
# 仅手机端（不含手表）也能运行；以下命令会把 CheryWatch 手表端一起嵌入手机 App
xcodebuild -project CheryControl.xcodeproj -target CheryControl -configuration Release \
  SYMROOT=/tmp/chery_build OBJROOT=/tmp/chery_build/obj \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
# 产物：/tmp/chery_build/Release-iphoneos/CheryControl.app（内含 Watch/CheryWatch.app）
```

- 不要传 `-sdk iphoneos`：手表目标需要用各自的 watchOS SDK 编译，传了会编不过。
- 车辆图片、车牌等是界面资源；车模车图在 `CheryControl/Assets.xcassets`，手表车图放在 `CheryWatch/Resources/StudioSUV.jpg`（普通资源文件）。本机没有 watchOS 模拟器运行时时，资源目录里的手表图片和图标会编译失败，所以手表端的车图不走资源目录，图标在 `project.pbxproj` 里被置空（手表上显示默认图标）。装了 watchOS 运行时后可把 `CheryWatch` 目标的 `ASSETCATALOG_COMPILER_APPICON_NAME` 改回 `AppIcon`。

### 2. 安装到手机

- 用 Xcode 直接 Run：手机和手表会一起安装（推荐，手表端必须走这条路，见第 5 节）。
- TrollStore 等免签工具只能装手机端，**手表端不会被推送**：watchOS 只接受正规签名的 App，免签安装的内嵌手表二进制没有签名。

### 3. 蓝牙钥匙本地配置

打开「我的 → 钥匙管理」，按 [蓝牙钥匙说明](docs/BLUETOOTH_KEY.md) 填入本车的钥匙材料并保存，再点「连接」完成一次配对。配置保存在手机钥匙串，不上传任何服务器。

### 4. 靠近自动解锁 / 远离自动上锁

首页右上角蓝牙图标点一下即开启「自动连接」：

- 之后打开 App 会自动恢复连接，不用每次点蓝牙按钮；
- 手机靠近车辆（信号强于 -85 dBm）自动连接并建立会话，拉门即开；
- 连续 3 次信号 ≤ -80 dBm 判定离开，自动发送上锁；
- 再点一下蓝牙图标断开。

钥匙材料未配置或需要重新配对时，会自动跳到钥匙页。

### 5. Apple Watch 遥控（手表 → 手机 → 车辆）

手表「控车」页顶部的 **蓝牙解锁 / 蓝牙上锁** 按钮发给手机，手机通过 `SelfKeyChannel` 走蓝牙发指令，不经过云端；其他按钮仍是云端控车。前提：手机在身边、App 未被手动划掉、本车钥匙已配置；手机没在连接时会自动拉起蓝牙，最多等待 20 秒。

安装手表端的步骤：

1. Xcode 登录 Apple ID（`Xcode › Settings › Accounts`），在 `CheryControl`、`CheryWatch`、`CheryWatchComplications` 三个目标选择该团队。
2. 手表 `Config/CheryWatch.entitlements` 含 App Group（用于表盘组件共享数据），免费账号无法申请：用免费账号时删除该文件里的 `com.apple.security.application-groups`，表盘组件将不显示车况，手表 App 功能不受影响。
3. 手机连线 Mac，手表与手机保持连接，Xcode 选择手机设备后 Run，Xcode 会同时安装手机与手表 App。
4. 免费账号签名 7 天过期，到期重新 Run 一次即可。
5. 手机端「我的 → 设置 → Apple Watch」可调整手表按钮顺序并手动同步；日常同步是自动的。

手表端目前是遥控模式，钥匙材料仍只保存在手机；手机不在身边时手表只能查看缓存。

## Android

需要 JDK 17、Android SDK 35。进入 android 目录执行 `./gradlew :app:assembleDebug`。正式签名请使用自己的本机/CI 配置，不包含开发者证书。地图功能需配置自己的地图 Key。

## HarmonyOS

使用 DevEco Studio 打开 harmony，安装 ohpm 依赖并配置自己的签名；本仓库不包含签名凭据。

## 范围与验证

iOS 云端协议核心测试与模拟器编译进行独立验证。Android、HarmonyOS 和 Home Assistant 源码一并提供，其设备安装和真实车辆操作需自行验证。开源整理与离线测试不会操作真实车辆。

非官方独立项目，使用者须拥有对应账号和车辆授权。软件免费，MIT 许可证。

## 蓝牙钥匙源码

见 [详细实现与接入说明](docs/BLUETOOTH_KEY.md)。无需开发者云端授权码，使用本地配置；官方车辆授权和车端认证仍保留。厂商二进制须自行合法取得，自研协议路径仍有车型/设备兼容边界。
