# 智联车控 · HarmonyOS

基于现有 iOS App 功能和风格实现的 ArkTS / ArkUI 原生应用，使用 `../sdk/chery-vehicle-sdk/harmony/chery` 本地 HAR 源码模块。不是安卓兼容包。

## 已实现

- 深色 / 薄荷绿登录、车库、车况、远程控制、账号和版本页面，沿用现有 App 图标。
- 验证码 / 密码登录，凭证仅在提交时使用；切换登录方式或手机号时清除输入。
- 发送短信前持久化 60 秒全局冷却；超时、429、5xx 不自动重发；明确拒绝解除冷却。
- 安全恢复会话、多车选择、手动刷新、返回前台只读刷新、NTSP 平台限制。
- 油量、续航、里程、门锁、发动机、空调、车窗和车端时间；缺失数据保留未知。
- 锁车、解锁、鸣笛闪灯、启动 / 关闭发动机、车窗关闭 / 通风 / 打开、尾门开 / 关、空调开 / 关共 12 项动作。
- 通过设置中的「车控前弹窗确认」决定直接发送或确认后发送，与当前 iOS 偏好一致。空调温度 16–30℃、时长 5–30 分钟；启动发动机 15 分钟。
- 位置查询并显示经纬度，校验坐标范围及 VIN，不擅自转换坐标系或使用手机位置。
- Asset Store 安全保存会话及原始指令票据；超过 SECRET 1024 字节的会话按 UTF-8 字节拆分，新分片全部成功后才提交索引，避免覆盖期间损坏旧会话。别名不含手机号、VIN 或 token。
- SDK 新增向后兼容的可选 `beforeSubmit` 回调。票据持久化失败不发送控制；超时、断网、重启和退出登录保留原票据并阻止新指令；最终成功 / 失败或明确拒绝才清除。

## 跟进 iOS 0.4.3 / build 9

- 首次启动显示「本 App 完全免费」声明；确认结果保存在本机，未确认时不能进入登录或车库页面。提供联系作者入口。
- 作者支持仅位于设置底部；登录页不展示赞助和关注按钮。
- 微信 / 支付宝赞助页使用 iOS 完全相同的原始 JPG，提供系统图片分享面板，不发起支付或读取支付结果。
- 抖音主页使用原始 HTTPS 分享链接；打开失败提供复制链接。
- 增加持久化「车控前弹窗确认」开关，默认关闭，与 iOS 一致。关闭后全部车控走一键发送，开启后统一弹窗；发送与回执保护始终生效。
- 设置及作者支持页返回时触发只读刷新。

## 打开和构建

需要 DevEco Studio 6.1.1 与 HarmonyOS API 24 SDK。最低系统 API 23 / HarmonyOS 6.1.0，目标 API 24，与现有 SDK 保持一致。

项目完整路径含中文，Hvigor 会拒绝直接编译。推荐在项目根目录执行：

```sh
./harmony/build.sh
```

脚本将当前源码及本地 SDK 同步到 `~/Library/CheryHarmony/build/CheryControl` 英文路径，执行依赖安装和 Release 构建，然后把 HAP 复制回原项目的 `dist/`。原始源码不移动；修改后重新运行脚本即可。

需要使用 IDE 时，先运行脚本，再打开英文路径下的 `harmony/` 工程。签名配置应保留在原始 `harmony/build-profile.json5` 或按签名工具要求另行签署产物，避免仅修改临时构建副本后被下次同步覆盖。

1. 用 DevEco Studio 打开 `~/Library/CheryHarmony/build/CheryControl/harmony/`，完成 Sync（OHPM 安装本地 SDK 依赖）。
2. 在 File → Project Structure → Signing Configs 中为 `default` 配置自己的调试签名。仓库不包含证书、私钥或发布凭证。
3. 连接兼容鸿蒙设备或配置模拟器，选择 entry 运行。
4. 在 DevEco Terminal 使用 IDE 配套的 Hvigor 执行：

```sh
cd ~/Library/CheryHarmony/build/CheryControl/harmony
ohpm install
hvigorw --mode module -p module=entry@default -p product=default -p buildMode=debug assembleHap --no-daemon
```

通常输出 `entry/build/default/outputs/default/entry-default-unsigned.hap` 或配置签名后的 HAP。若终端没有 `hvigorw`，使用 DevEco 自带的 Hvigor 路径或 IDE 的 Build Hap(s) 菜单。

`build-profile.json5` 注册 entry 和本地 chery HAR。依赖指向现有 SDK 源码，升级 SDK 时需保留 `beforeSubmit` 扩展。API 23 起 HTTP `maxRedirects: 0` 的限制来自 SDK，不能直接下调最低 API。

## 离线验证

```sh
cd harmony/tests
npm ci
npm test
```

测试执行转译后的实际 `Models.ets`、`SecureStore.ets`、`VehicleService.ets` 和 SDK 源码，模拟鸿蒙系统加密、Asset Store 和 HTTP。覆盖 12 项动作路由及空调参数、发送前落盘、存储失败不发送、原票据恢复、断网与退出保留票据、最终回执清除、会话分片及原子替换、车况和位置校验，同时运行 SDK 协议契约测试。所有数据为合成数据，不连接车辆，不发送真实短信。

本机已安装 DevEco Studio 6.1.1.460 / HarmonyOS SDK 6.1.1.125（API 24）。原生 ArkTS 编译、资源检查、Release HAP 打包已通过，产物为 `../dist/CheryControl-0.4.3-harmony-unsigned.hap`。HAP 内版本 0.4.3 / build 9，包含实际 Ark 字节码与原始收款码资源。

构建日志仍有 SDK 的异常处理提示和部分 API 弃用警告，不影响当前 API 24 编译。未完成签名、模拟器界面验证或真机测试；未签名 HAP 不能直接安装到普通手机。Node 测试模拟系统安全存储，不能替代真机 Asset Store 验证。

## 与 iOS 的差异及联调边界

- 位置目前显示坐标，未接入地图组件或导航。
- 版本页展示本包版本，尚未接入在线更新下载。现有 iOS 更新接口的 IPA 筛选与导出不能用于鸿蒙；鸿蒙发布制品、渠道和安装分发需独立配置后接入。
- 无演示登录入口、无模拟执行成功。SDK 不包含 BLE 钥匙实现。
- 短信默认无滑块结果，若服务端要求滑块会显示拒绝业务码；未集成官方滑块页面。
- 解锁、熄火、尾门、寻车、空调沿用 iOS 实验接口与参数，仍需针对真实车型验证。请求受理不代表执行成功。
- 本次未验证真实账号登录、短信、车辆读写及具体机型支持。

本机环境、签名与分发限制详见 [ENVIRONMENT.md](ENVIRONMENT.md)。

安全存储参照华为 [Asset Store API](https://developer.huawei.com/consumer/en/doc/harmonyos-references/js-apis-asset/)；工程使用 [Stage 模型目录结构](https://developer.huawei.com/consumer/en/doc/harmonyos-guides/ide-project-structure/)。
