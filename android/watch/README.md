# 智联车控 · Watch 5 APK 测试版 0.2.0

目标是支持 APK 的国行 Xiaomi Watch 5，不是 REDMI Watch 5 的 Vela 快应用。不依赖 Google Play Services 或 Wear OS API；最低 Android 8/API 26。尚未连接 Watch 5 实机，安装兼容性、系统键盘、网络、Keystore 和后台限制需实测。

## 当前功能

- 独立手表包名 `io.github.cherycontrol.watch`，不覆盖手机版。
- 圆屏滚动界面；奇瑞密码/验证码登录、智云验证码及设备验证、多车选择。
- 云端门锁、空调、油量/电量、剩余续航和报告时间；未知保持未知。
- 锁车、解锁、鸣笛闪灯、空调开启（16–30°C 可调/10 分钟，默认 24°C）、关闭；所有车控发送前确认车辆尾号。
- “已受理”与最终回执分开显示，待确认时禁止新控制，手动查询原回执，不自动重发。
- 复用手机端服务、串行队列和发送前加密票据落盘；退出保留待确认指令。


## 构建与安装

在 Android 工程根目录配置 JDK 17 和 Android SDK 35 后运行：

```sh
./gradlew :watch:assembleDebug :watch:lintDebug
adb devices -l
adb -s <手表设备序列号> install -r watch/build/outputs/apk/debug/watch-debug.apk
adb -s <手表设备序列号> shell am start -n io.github.cherycontrol.watch/io.github.cherycontrol.WatchActivity
```

分发文件：仓库 `dist/CheryControl-Watch5-0.2.0-debug.apk`。使用调试签名，只作为联调包，未发布平台。ADB 安装前须在手表开启并授权调试，安装目标应明确指定手表。可先读取兼容信息：

```sh
adb -s <手表设备序列号> shell getprop ro.build.version.sdk
adb -s <手表设备序列号> shell wm size
adb -s <手表设备序列号> shell wm density
```

## 验证范围

APK 构建及 Lint；复用的手机端与 SDK 单元测试。Android 15 模拟器已安装启动，并按 466×466 / 240 dpi 检查登录界面后恢复原显示配置。截图位于 `Preview/watch-0.1.0/login-466.png`，该截图是小屏模拟，不能代表实表圆屏验收。未使用真实凭证、未发短信或车控。

## 圆屏模拟器离线演示

仅 Debug APK 支持，不创建车云客户端、不读取真实凭证，退出进程后模拟指令不保留：

```sh
adb -s <模拟器序列号> shell am force-stop io.github.cherycontrol.watch
adb -s <模拟器序列号> shell am start -n io.github.cherycontrol.watch/io.github.cherycontrol.WatchActivity --ez demo true
```

页面显示“离线演示”，可检查车控确认、待确认时禁用其他按钮、查询回执后解除保护及刷新模拟车况。正常启动不带 `demo` 参数即可返回真实登录入口。Wear OS 官方镜像用于通用圆屏 APK 验证，不代表国行 Watch 5 系统。


2026-11-29 圆屏复验：新建 `CheryWatchRound` AVD，官方 Wear OS 5 / Android 14 ARM64 镜像，466×466 / 320 dpi、圆屏。APK 安装启动、系统输入法弹出正常；离线模拟解锁确认后，待确认期间解锁按钮禁用。截图位于 `Preview/watch-wearos-0.1.0/`。未在此模拟器使用真实凭证或发起车云请求。

离线流程结果：查询模拟原回执后，车控按钮恢复可用；手动刷新显示“未锁车”，与模拟解锁结果一致。模拟器保留运行，ADB 设备为 `emulator-5556`，AVD 名称 `CheryWatchRound`。

## 0.2.0：圆屏布局与交互重做

- 爱车首屏集中显示续航、门锁、空调和锁车/寻车，底部固定“爱车 / 车控 / 更多”导航。
- 车控为四宫格，空调有 16–30°C 步进调温（运行 10 分钟）；提交前确认目标车辆、动作和温度，取消不发送。
- 确认、待确认、执行成功分别展示；查询原回执后才解除重复发送保护。空调与回执页固定返回入口。
- 登录分为验证码、密码和设备验证模式；输入草稿仅保留在内存，提交后清除密码/验证码。验证码倒计时原位更新，忙碌时禁用交互；错误显示在顶部；刷新保留页面位置。
- 复用手机版 Material 图标，许可证随包附带。提供旋钮滚动事件支持；实体表冠行为仍需实机测试。

新版安装包：`dist/CheryControl-Watch5-0.2.0-debug.apk`，versionCode 2，沿用调试签名可覆盖测试包。圆屏测试截图和记录位于 `Preview/watch-redesign/`。

## 0.2.1：登录错误说明

默认协议的短信请求、验证码校验和密码登录保留脱敏后的服务端说明，显示阶段、HTTP 状态与业务码；不记录请求体、验证码和 token。不修改 SDK 请求参数、地址和重试策略。失败响应不会自动重试，原短信冷却分类保留。新增五项合成数据测试，覆盖短信/登录阶段区分、999 说明、HTTP 错误、成功/非登录透传、脱敏与冷却语义。

安装包 `dist/CheryControl-Watch5-0.2.1-debug.apk`，versionCode 3。真实短信请求观察到 HTTP 200 / 业务 500 的每小时获取上限提示；该观察不代表提交验证码登录成功，也不能据此解释任意 999。
