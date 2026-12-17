# 安卓在线更新

## 服务端参数与 iOS 隔离

同一个公开服务：`https://deploy.wfsever.cn/api/update/cherry-car`，项目 ID 10。

| 参数 | Android | iOS（保持原配置） |
|---|---|---|
| platform | android | ios |
| arch | universal | arm64 |
| package_type | installer | archive |
| channel | stable | stable |
| component | main | main |
| asset_key | main | main |
| 文件扩展名 | .apk | .ipa |

`build` 从真实 APK 的 versionCode 读取。按 Release Hub 新规则，仅比较同平台、同渠道线上记录，不再要求百万号段、跨平台唯一或增加编号偏移。历史包已有的大构建号保持递增，不能重置。完整长期规则见 [Release Hub 发布规则](../ops/RELEASE_HUB.md)。

2026-11-28 只读核对结果：

- Android / universal / installer：HTTP 200，`update_available=false`。
- Android / universal / apk：HTTP 422，`package_type 选项不正确`；不能把 APK 扩展名当作 package_type。
- iOS / arm64 / archive、build=0：返回现有 iOS 0.4.4 / build 10 的 IPA。
- 同时 Android / universal / installer、build=0：仍返回无更新，没有返回 iOS 制品。
- 已认证的项目版本列表仅有已发布 iOS build 9、10；读取时未输出或保存发布令牌。

本次没有创建、上传、发布或修改任何远端版本，也没有更改 iOS 源码或 `ops/publish.mjs` 的 iOS 发布约束。

## 客户端流程

每个应用进程静默检查一次，失败不打断登录和车控。登录页、设置均可进入「版本与更新」手动检查，发现新版本显示入口；下载仅由用户点击触发，使用独立匿名 HTTPS 请求，不传递车控会话、账号凭证或发布令牌。

仅接受项目 10 的 published / stable 元数据，并严格匹配安卓参数、release_id、APK 文件名和构建号。下载地址只能为相同 HTTPS 域名的 `/api/download/{artifact_id}`，不跟随重定向；元数据上限 256 KiB，APK 上限 250 MiB。损坏、取消、错误大小或哈希的临时文件会清理。

下载完成后校验文件长度与 SHA-256，再核对 APK 内部包名 `cn.wfsever.cherycontrol`、版本名、versionCode、非调试标记，以及已安装应用和候选 APK 都使用原发布证书：

`7baf0598f5436fc71dfb31109b7eb2d598c53352b39f94ee41240851cf4c7fd5`

用户点击安装时再次校验；若未允许安装，打开本应用的「允许安装未知应用」系统设置，返回后由用户再次点击安装。经只读、未导出的 ContentProvider 和临时 URI 授权交给系统安装器，仍需系统确认，不静默安装。

离开更新页或进入后台会取消在途传输；未交给安装器的文件在页面销毁后清理。已交给系统安装器的文件保留，后续进入更新页时清理超过 7 天的缓存，避免安装器尚未读取时删包。

## 后续发布

使用本机原有发布密钥，递增 versionCode，详见 `SIGNING.md`。上传元数据必须填写 Android / universal / installer、main / main，版本号和构建号必须与 APK 内部一致。不要用受限为 iOS 的 `ops/publish.mjs` 入口发布安卓，更不要覆盖现有 iOS release 或 IPA。可在服务端管理界面创建独立安卓版本；发布前核对构建号、平台和文件校验值。

本次 Android 0.1.3 / build 1000001 仅生成本地正式 APK，没有上传发布。当前服务端无安卓更新属于预期状态。包的 SHA-256、签名与发布参数另附在 dist 的 metadata.json 中（不含私钥或令牌）。

## 验证

release 构建成功，33 项离线测试通过，Lint 0 错误。更新专项覆盖安卓查询参数、无更新响应、iOS / 错项目 / 错制品拒绝、版本和证书不匹配、同源 ID 路径、重定向拒绝、匿名请求头、下载大小与哈希、取消及损坏清理。尚未在真机验证系统授权 / 安装器、前后台切换和真实新版 APK 下载升级。

## 2026-11-29 正式发布

Android 0.1.4 / build 1000002 已上传并发布为 release 30、artifact 34，使用 `android / universal / installer`。公开下载：https://deploy.wfsever.cn/api/download/34。

发布前后均核对 iOS：仍为 0.4.6 / build 12、release 29、artifact 33，SHA-256 未变。Android build 1000001 查询返回新版本，build 1000002 查询无更新；平台下载 SHA-256 与本地签名包一致。

新增独立入口 `ops/publish-android.mjs`，固定安卓参数，在上传前验证 APK 包名、实际版本、非调试标记与原发布证书，旧 iOS 发布入口不变。

```sh
node ops/publish-android.mjs --version 0.1.4 --build 1000002 --file dist/CheryControl-Android-0.1.4-release.apk --notes-file ops/releases/android-0.1.4.txt --publish --dry-run
```

后续发布更换实际版本、构建号及包路径；先 dry-run，确认后去掉 `--dry-run`。缺省不发布，仅上传草稿；必须显式 `--publish` 才发布。凭证沿用本机钥匙串，移动端包不包含发布令牌。

## 2026-11-29：0.1.6 发布

Android 0.1.6 / build 1000004 已发布，release 34 / artifact 38，公开下载：https://deploy.wfsever.cn/api/download/38。沿用原发布证书，包含 0.1.5 页面交互重做及 0.1.6 车辆侧影优化。

旧版安卓查询可发现 0.1.6，当前版查询无更新；公开 APK 已回读，与本地签名包字节、大小和 SHA-256 一致。发布前后 iOS 均为 0.4.7 / build 13，release / artifact / SHA-256 未变。详情见 `../dist/CheryControl-Android-0.1.6-published.json`。


2026-11-29：Android 0.1.7 / build 1000005 已发布 stable，release 35 / artifact 39，下载：https://deploy.wfsever.cn/api/download/39。旧版安卓可发现更新，当前版无更新；公开下载大小和 SHA-256 与本地签名包一致。发布前后 iOS 更新响应完全一致（0.4.7 / build 13）。详见 `../dist/CheryControl-Android-0.1.7-published.json`。


2026-11-29：Android 0.2.0 / build 1000010 已发布 stable，release 37 / artifact 41，下载：https://deploy.wfsever.cn/api/download/41。旧版可发现更新，当前版无更新，公开下载大小和 SHA-256 与本地原签名包一致。发布前后 iOS 更新响应完全一致。记录见 `../dist/CheryControl-Android-0.2.0-published.json`。


2026-11-29：Android 0.3.0 / build 1000012 已发布 stable，release 38 / artifact 42，下载：https://deploy.wfsever.cn/api/download/42。旧版可发现更新，当前版无更新，公开下载大小和 SHA-256 与本地原签名包一致。发布前后 iOS 更新响应完全一致。记录见 `../dist/CheryControl-Android-0.3.0-published.json`。


2026-11-29：Android 0.3.1 / build 1000013 按新版 Release Hub 规则发布 stable，release 44 / artifact 48。下载：https://deploy.wfsever.cn/api/download/48。创建 JSON 显式传 android，上传前核对返回版本身份，包内版本/原证书/服务器文件及匿名回读大小、SHA-256 全部核对。旧版本可发现更新，当前版本无更新，全部 iOS 版本/制品身份和校验值未变。发布规则已写入 ../AGENTS.md 与 ../ops/RELEASE_HUB.md，并由 21 项发布流程测试覆盖。详情见 ../dist/CheryControl-Android-0.3.1-published.json。

## 2026-11-30 新手机包身份

新 applicationId 为 cn.wfsever.cherycontrol，继续使用原发布证书及单调构建号。更新安装校验与安卓发布工具均固定核对新包名，拒绝混用历史 io.github.cherycontrol 包。旧版 App 不能原地升级到新包；首次需独立安装并重新登录、配置组件。未修改远端旧发布记录。

## 0.4.4 / 1000028 本地排查候选（未发布）

用户反馈近期更新可能提示签名/哈希失败。重新读取线上 Android/stable 0.4.3 / 1000027，匿名下载 artifact58 的大小与 SHA-256 一致，原证书验签通过；Android35独立模拟器安装原签名0.4.2，通过实际 AppUpdateTransfer 下载和 ApkUpdateVerifier 原生校验0.4.3，未复现失败。当前不能确定用户设备上的原因，仍需报错原文及安装版本/构建号。

旧更新页把检查元数据、下载、APK验证及网络错误统一显示为“文件或元数据未通过校验，或网络不可用”。本地新候选按阶段和枚举显示明确原因，分别识别当前安装证书与候选证书不匹配、文件大小、SHA-256、调试标记、包名/版本、APK解析/信息缺失，以及SSL网络连接。消息不回显服务器正文、URL或异常原始内容；诊断日志只增加阶段和本地错误类别。所有原校验保持，未放宽签名或哈希要求。安装前复核失败会撤销已验证文件入口，需重新下载。

158项宿主、58项SDK离线测试，2项设备测试（原版真实匿名下载校验、隔离错误UI注入）通过，release构建、Lint和watch共享编译通过。候选原发布签名，未发布平台；不将提示改进宣称为已确定或修复用户手机的根因。
