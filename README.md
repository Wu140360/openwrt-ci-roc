<div align="center">
<h1>OpenWrt — 云编译（兆能 M2 无 WiFi 专用分支）</h1>

## 特别提示

- **本人不对任何人因使用本固件所遭受的任何理论或实际的损失承担责任！**
- **本固件禁止用于任何商业用途，请务必严格遵守国家互联网使用相关法律规定！**

> 本分支 `zn-m2-nowifi-aurora-final` 仅用于编译 **兆能 M2（ZN M2 / zn_m2）** 一台机型的无 WiFi 固件。
> 其它机型配置、工作流与「单独编译软件包」相关文件已从本分支移除。
> 逐条需求核查、外链验证与依赖/冲突检查见 [BUILD_REPORT.md](BUILD_REPORT.md)。

## 项目说明
- 默认管理地址：**`192.168.2.1`**，默认用户：**`root`**，默认密码：**`none`**
- 云编译来源：[haiibo/OpenWrt](https://github.com/haiibo/OpenWrt) · 问题合集：[LiBwrt/LibWrt issues](https://github.com/LiBwrt/LibWrt/issues) · 固件源码：[laipeng668/LibWrt](https://github.com/laipeng668/LibWrt) `25.12-nss`

## 定制固件
- 登录 Github，fork 本仓库；在 `configs/ZN-M2.NoWiFi.config` 与 `configs/General.config` 改插件（不需要的把 `y` 改成 `n`，仅加 `#` 无效）。
- 默认 IP、署名、主题、Lucky 小满版本解析、无 WiFi 处理在 `scripts/Roc-script.sh`。
- 点击 `Actions` → `ZN-M2-NoWiFi-Final` → `Run workflow`（`lucky_version=auto` 自动取最新版）。
- 编译约 1-2 小时，完成后在 [Releases](https://github.com/Wu140360/openwrt-ci-roc/releases) 对应 Tag 下载固件。

## 页面预览
![Homepage](Homepage.png)
</div>
