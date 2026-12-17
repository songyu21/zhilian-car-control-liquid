# 鸿蒙构建环境

本机为 macOS / Apple Silicon。官方 DevEco CLI 安装在：

```text
~/Library/CheryHarmony/tools/node_modules/.bin/devecocli
```

使用华为官方下载中心的 DevEco Studio 6.1.1 Release（6.1.1.460，ARM64）安装包。SDK、Node、Hvigor、OHPM 和 JBR 以 DevEco 自带版本为准；工程最低 API 23、目标 API 24。

已安装到 `/Applications/DevEco-Studio.app`。已验证工具版本：Node 18.20.1、JBR OpenJDK 21.0.8、OHPM 6.1.2.285、Hvigor 6.24.7；SDK 为 HarmonyOS 6.1.1.125 / API 24。

构建入口为 `./build.sh`，仅为当前构建进程配置工具路径，不覆盖系统 Node 或 Java。脚本自动同步到英文路径，以满足 Hvigor 不允许中文项目路径的限制。可通过 `CHERY_STUDIO_ROOT` 指定另一套 DevEco 的 Contents 目录。需要在终端直接使用工具时执行 `source ./harmony/env.sh`；该操作只影响当前终端，不修改 shell 配置文件。

## 真机安装与签名

未签名 HAP 不能直接安装到普通鸿蒙手机。没有自有手机仍可编译、使用模拟器，也可给朋友的设备制作调试包。签名方需要华为开发者账号及匹配的证书和 Profile；调试 Profile 需要包含每台目标设备的 UDID。

调试版只能安装到 Profile 授权设备。让普通用户安装，需走开发者中心支持的邀请测试、公开测试或正式上架等分发流程。不能把普通自签名包当成通用可安装包。

- [华为官方安装与签名 FAQ](https://developer.huawei.com/consumer/cn/doc/App/agc-help-releasefaq-0000001110342644/)
- [调试设备注册](https://developer.huawei.com/consumer/cn/doc/App/agc-help-add-device-0000001946142249/)
- [官方分发流程](https://developer.huawei.com/consumer/cn/appgallery/devstart/)

## 在线更新服务现状

现有 `deploy.wfsever.cn/api/update/cherry-car` 接口对 `platform=harmonyos` 和 `platform=harmony` 均返回 HTTP 业务码 422「platform 选项不正确」。不能将 iOS 的 IPA 更新接口直接视为鸿蒙 HAP 更新服务。本轮不更改部署服务或发布新版本；鸿蒙在线更新需服务端先增加明确的平台和 HAP 制品支持。

## 已验证产物

`../dist/CheryControl-0.4.3-harmony-unsigned.hap`，版本 0.4.3 / build 9，Release 模式，包名 `io.github.cherycontrol`。原生 ArkTS 编译、资源与打包检查通过；离线 App / SDK 协议契约测试通过。构建未配置 signingConfig，产物明确为未签名包。

SHA-256：`a622d922ca59f0e5d5c4218cac1e2321624f3d0f9ba98936eba5b83cf3d7defb`。

模拟器工具已安装，API 24 手机镜像可查询；当前未创建模拟器、未安装镜像，也未连接真机。
