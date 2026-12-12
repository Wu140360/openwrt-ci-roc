<div align="center">
<h1>OpenWrt — 云编译（兆能 M2 专用分支）</h1>

## 特别提示

- **本人不对任何人因使用本固件所遭受的任何理论或实际的损失承担责任！**

- **本固件禁止用于任何商业用途，请务必严格遵守国家互联网使用相关法律规定！**

## 项目说明
- 默认管理地址：**`192.168.2.1`**，默认用户：**`root`**，默认密码：**`none`**
- 云编译来源：[haiibo/OpenWrt](https://github.com/haiibo/OpenWrt)
- 上游源码：[laipeng668/LibWrt](https://github.com/laipeng668/LibWrt) `25.12-nss`（IPQ60XX / IPQ807X 满血 NSS 支持）
- 本分支 Releases：[Wu140360/openwrt-ci-roc/releases](https://github.com/Wu140360/openwrt-ci-roc/releases)

## 本分支用途
- 分支 `zn-m2-nowifi-nss-aurora` 仅构建 **兆能 M2（zn_m2）** 一种机型，其它机型配置与工作流已移除。
- 设备配置：`configs/ZN-M2.NoWiFi.config`；通用插件与语言配置：`configs/General.config`。
- 定制动作（默认 IP、主题、q6_region、第三方源码拉取）：`scripts/Roc-script.sh`。
- 逐条需求核查、依赖与冲突检查、链接核验结论见 [BUILD_REPORT.md](BUILD_REPORT.md)。

## 定制固件
- 不需要的软件包请把 `y` 改成 `n`，仅在前面添加 `#` 是无效的。
- 插件对应名称及功能请参考恩山网友帖子：[OpenWrt软件包全量解释](https://www.right.com.cn/FORUM/forum.php?mod=viewthread&tid=8384897)。
- 固件构建只会拉取设备配置和 `configs/General.config` 中实际启用的第三方软件包，并始终使用对应分支的最新提交。
- 每次固件构建都会记录第三方仓库的实际分支和 commit，并在 Release 中附带 `<固件前缀>.third-party-sources.txt` 供核对；该记录文件不会写入固件。
- 修改配置后，在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom` 即可编译（仅 `workflow_dispatch`，push 不会自动触发）。
- 可选输入 `lucky_version`：`auto` 从 [release.66666.host](https://release.66666.host/) 自动解析 Lucky 小满最新稳定版，也可填具体版本号。
- 编译大概需要 1-2 小时，编译完成后在本仓库 [Releases](https://github.com/Wu140360/openwrt-ci-roc/releases) 对应 Tag `ZN-M2-NoWiFi-FullNSS` 内下载固件。
- Lucky 版本模块对照：[lucky666.cn/docs/build-variants](https://lucky666.cn/docs/build-variants)。

## 页面预览
![Homepage](Homepage.png)
</div>
