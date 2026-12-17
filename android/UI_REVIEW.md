# Android 0.1.5 页面与交互检查

本轮直接修改原生安卓应用，以同仓库当前 iOS SwiftUI 和本轮模拟器截图为参照；不是网页原型。iOS 参考和 Android 原始截图保存在 `../Preview/android-redesign/`，概览为 `preview-overview.png`。车况均为合成演示数据。

## 对照与改动

| 步骤 | 页面 / 操作 | 结果与证据 |
|---|---|---|
| 1 | 登录 | 分段登录、同组输入、内联倒计时，按钮有效性随输入变化；切换清空凭证并保留手机号，验证码前导零保留。`android-login.png` |
| 2 | 车库首页 | 概览、状态标签、三项指标、四个常用卡片、车窗条和更多分组；对照 `ios-reference.png` 与 `android-home.png`。图标使用 Android 可分发的 Material Icons / Font Awesome，字体和系统栏遵循安卓平台。 |
| 3 | 点击车控 / 取消 | 原生按压、涟漪、触觉与底部确认；取消不改状态。`android-confirm.png` 及 UI 自动检查。 |
| 4 | 受理与最终回执 | 单项加载与过程提示，最终成功后更新；待确认票据仍阻止新控制。`android-receipt.png`，真实网络边界由原服务测试覆盖。 |
| 5 | 空调 | 点按开关、长按水平滑调、底部温度滑杆和时长加减共用请求路径；确认取消保留已提交温度，成功回执后才记入。`android-climate.png`。 |
| 6 | 车窗 / 切车 | 关闭 / 通风 / 打开选中映射为 0 / 2 / 1；切车刷新状态和对应空调偏好，DTSP 位置仍禁用。自动操作检查通过。 |
| 7 | 设置 | 分组底部面板，确认偏好保存；支持作者入口保留。`android-settings.png`。 |
| 8 | 更新 / 诊断 / 赞助 | 统一组件、边距、按钮与返回入口，保留原匿名更新、诊断导出和原始收款码。`android-update.png`、`android-diagnostics.png`。 |
| 9 | 下拉与面板手势 | 下拉仅查询车况，空调水平手势和纵向滚动分开处理；普通面板可从头部下滑关闭。免费声明仍须显式确认。 |
| 10 | 窄屏 / 大字体 | 343 dp、130% 字号检查，指标适配、卡片等高且有实际可用高度，内容可继续滚动。`android-narrow-large-font.png`。 |
| 11 | 正式包 | 模拟器验证原签名 0.1.4 → 0.1.5 覆盖安装；release 非 debuggable，忽略 preview 参数，保留免费声明确认。`android-release-login.png`、`release-verification.json`。 |

## 验证范围

- Android / SDK 45 项离线测试通过；Release / Debug 构建与 Lint（0 错误）通过。
- 本轮 Android 15 模拟器 23 项操作检查通过，另补头部下滑收起、窄屏卡片等高和正常视口四卡可用高度检查。记录为 `smoke-results.json`。
- 自动化脚本 `tools/ui_smoke.py` 只允许专用 emulator-5554 和 Debug 包，并清空该虚拟设备中本应用数据。预览使用合成车辆，不触发真实 SDK 车控或短信。
- 截图和正常视口参考已对照检查；接近 iOS 的信息层级和操作流程，并不声称字体、SF Symbols 或系统框架像素级相同。
- 未做真实账号、实车控制、真实短信自动填充或 TalkBack 完整验收；不从截图推断无障碍合规。位置仍调用系统地图，不冒充 iOS 内嵌地图。

## 本次交付

`../dist/CheryControl-Android-0.1.5-release.apk`，versionCode=1000003，固定原发布签名。本次只生成本地包，没有上传或覆盖平台上的 0.1.4；iOS 源码与制品未修改。
