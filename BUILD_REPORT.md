# 兆能 M2 无 WiFi 固件 · 需求核查与编译说明

- **操作分支**：`zn-m2-nowifi-aurora-final`（新建，基于本仓库已有分支 `zn-m2-nowifi-512m-usb` @ `8b5b67b`；该分支曾成功产出 `ZN-M2-NoWiFi-Custom` 固件，作为可运行基线）
- **主仓库**：`Wu140360/openwrt-ci-roc`（master `7d8d819`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss` @ `7c3dc56`（已拉取并逐文件阅读）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`（复用仓库已注册工作流 ID `438988832`，显示名 `ZN-M2-NoWiFi-Final`；仅 `workflow_dispatch`，不会因 push 自动触发）
- **Release Tag**：`ZN-M2-NoWiFi-Final`
- **核查结论**：12 条要求全部有对应配置/脚本/外链证据；核查报告提交后才触发编译。

---

## 一、逐条需求核查

| # | 要求 | 落实方式 | 结论 |
|---|---|---|---|
| 1 | 完全不要 WiFi，尽量缩减 q6_region | 设备配置把 `kmod-ath11k* / ath11k-firmware-* / wpad-* / hostapd-common / ipq-wifi-zn_m2 / kmod-ath / mac80211 / cfg80211 / iw / wireless-regdb / wifi-scripts / kmod-qca-nss-drv-wifi-meshmgr` 全设 `=n`；`Roc-script.sh` 另从 `target/linux/qualcommax/Makefile` 的 `DEFAULT_PACKAGES` 裁掉 `wpad-openssl / kmod-ath11k* / kmod-qca-nss-drv-wifi-meshmgr`，并清空 `Device/zn_m2` 的 `DEVICE_PACKAGES`，禁掉 `ipq6000-m2.dts` 的 `&wifi` 节点；`ipq6018-512m.dtsi` 的 `q6_region` 从 `0x3700000`(55MB) 改为 `0x01000000`(16MB) | ✅ 无 WiFi 且 q6 取仓库注释给出的最小值 16MB；官方议题 #166 明确「不需要 WIFI 可正常使用带满血 NSS 的无 WIFI 固件」 |
| 2 | 满血 NSS，排除 WiFi 部分 | 保留 `target/linux/qualcommax/Makefile` 中全部非 WiFi `kmod-qca-nss-drv-* / kmod-qca-nss-ecm / kmod-qca-nss-dp / kmod-nss-ifb`；仅剔除 `kmod-qca-nss-drv-wifi-meshmgr`；`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`（沿用本仓库 `IPQ60XX.config` 的 LibWrt 写法，非 WiFi 特性全部可用） | ✅ |
| 3 | 完整 USB 挂 U 盘 | `ipq6018-common.dtsi` 已启用 `&usb2 / &usb3 / &ssphy_0 / &qusb_phy_0 / &qusb_phy_1`；配置补 `kmod-usb3 / usb-dwc3 / usb-dwc3-qcom / usb-storage / usb-storage-extras / usb-storage-uas / block-mount / fs-vfat|exfat|ntfs3|ext4|f2fs / nls-cp437|iso8859-1|utf8 / usbutils / lsblk / blkid / fdisk / e2fsprogs / fstrim / hdparm`；挂载页面由 `block-mount + luci-mod-system` 提供，未另装 diskman（与 Lucky 存储管理重复） | ✅ |
| 4 | ttyd 终端 + 配置/调试工具 | `ttyd + luci-app-ttyd + luci-i18n-ttyd-zh-cn`；工具：`htop / nano-full / curl / ca-bundle / tcpdump / iperf3 / ethtool / ip-full / coremark / usbutils / lsblk / blkid / fdisk / e2fsprogs / fstrim / hdparm` | ✅ |
| 5 | Aurora 主题、全插件有 LuCI 页、全简体中文 | `luci-theme-aurora + luci-app-aurora-config + luci-i18n-aurora-config-zh-cn`，并写 `files/etc/uci-defaults/99-znm2-aurora` 锁定默认主题；`CONFIG_LUCI_LANG_zh_Hans=y`、禁用 `zh_Hant`；各插件 LuCI 页与 zh-cn i18n 见第三节 | ✅ |
| 6 | 齐全基本网络功能 | `ppp / ppp-mod-pppoe / luci-proto-ppp / luci-proto-ipv6 / odhcp6c / odhcpd-ipv6only / firewall4 / dnsmasq-full / ip-full / kmod-nft-tproxy / kmod-tun / kmod-inet-diag` + NSS 默认包带来的 GRE/L2TP/PPTP/VXLAN/VLAN/Bridge/MAP-T/TUN6RD/TUNIPIP6/MATCH/MIRROR/IGS/Qdisc 等 | ✅ |
| 7 | OpenClash / UPnP / 集客AC / WireGuard / nlbwmon / KMS / Lucky 小满 | 见第三节逐项；OpenClash 官方 master、Lucky 小满动态最新版不写死 | ✅ |
| 8 | 常用配置维护测试 | `luci-app-firewall / luci-app-package-manager / luci-app-cpufreq`（默认设置带入）+ `htop / coremark / iperf3 / tcpdump / ethtool / e2fsprogs / fdisk / fstrim` 等 | ✅ |
| 9 | 性能/稳定/降体积/不冗余/不阉割 | 默认 `-Os -pipe -mcpu=cortex-a53`；`CONFIG_CCACHE=y / zram-swap / autocore`；`CONFIG_RUBY_ENABLE_YJIT=n` 避免 Rust host 编译；`dnsmasq=n + dnsmasq-full=y` 去重；不编译 Go 源码、不编译 WiFi 包、不装 PassWall/Aria2/DDNS/ACME/WoL/FRP/Samba/Diskman/OpenList2 等计划外或与小满重复的包；未删必要功能 | ✅ |
| 10 | 剔除其它机型 | 仅 `CONFIG_TARGET_DEVICE_..._zn_m2=y`；删除 `JDCloud*.config / IPQ60XX.config / IPQ807X.config / x86-64.config / Packages.config` 及对应 8 个机型工作流、`Build-Packages.yml`、`Trigger-All-Workflows.yml`、`SDK-script.sh`、诊断日志；只保留 `Build-OpenWrt.yml` 与 `ZN-M2-NoWiFi-Final.yml` | ✅ |
| 11 | 依赖与冲突检查 | 见第四节 | ✅ |
| 12 | 引用链接与包管理上游 | 见第五节；并修正 README、Roc-script 中指向旧仓库的链接 | ✅ |

---

## 二、硬件改动对应处理

- **512M 内存硬改**：`ipq6000-m2.dts` → `ipq6000-cmiot.dtsi` 已无条件 `#include "ipq6018-512m.dtsi"`（512M 内存布局），故无需依赖 `CONFIG_ATH11K_MEM_PROFILE_512M`（那是 ath11k 驱动内存档，WiFi 已整体移除）。上一版成功固件 manifest 中内核为 `6.12.118`。
- **USB3.0 硬改**：LibWrt 的 `ipq6018-common.dtsi` 已把 `&usb3 / &ssphy_0 / &qusb_phy_0/1` 设为 `okay`，配置侧补齐驱动与文件系统即可。
- **96M 大分区 U-Boot**：暗云扩容版 U-Boot 把 `rootfs` 合并到约 96MiB（`0:rootfs` 约 `0x06080000`）。本机型走 `Device/UbiFit`，UBI 卷自动适配 MTD，**不写死** `CONFIG_TARGET_ROOTFS_PARTSIZE`（写死反而会撑爆 96MiB）。上一版实测 `sysupgrade.bin` 约 51.6MB、`factory.ubi` 约 53.6MB，均落在 96MiB 内。

---

## 三、插件 / LuCI 页面 / 简体中文 / Lucky 小满

| 插件 | 包 | LuCI 页面 | 简体中文 |
|---|---|---|---|
| OpenClash | `luci-app-openclash`（`vernesong/OpenClash` master，每次取最新） | 自带 | 包内 `po/zh-cn` 编译进包，无单独 i18n 包 |
| UPnP | `miniupnpd`（nftables 变体）`+ luci-app-upnp` | `luci-app-upnp` | `luci-i18n-upnp-zh-cn` |
| 集客 AC | `gecoosac + luci-app-gecoosac`（`laipeng668/luci-app-gecoosac` main） | `luci-app-gecoosac` | `luci-i18n-gecoosac-zh-cn` |
| WireGuard | `wireguard-tools + kmod-wireguard + luci-proto-wireguard` | 网络-接口协议页 | `luci-i18n-base-zh-cn` 覆盖（`luci-proto-wireguard` 无独立 po） |
| nlbwmon | `nlbwmon + luci-app-nlbwmon` | `luci-app-nlbwmon` | `luci-i18n-nlbwmon-zh-cn` |
| KMS | `vlmcsd + luci-app-vlmcsd` | `luci-app-vlmcsd` | `luci-i18n-vlmcsd-zh-cn` |
| Lucky 小满 | `lucky`（动态小满二进制）`+ luci-app-lucky + luci-i18n-lucky-zh-cn` | `luci-app-lucky` | `luci-i18n-lucky-zh-cn` |
| ttyd | `ttyd + luci-app-ttyd` | `luci-app-ttyd` | `luci-i18n-ttyd-zh-cn` |
| Aurora | `luci-theme-aurora + luci-app-aurora-config` | `luci-app-aurora-config` | `luci-i18n-aurora-config-zh-cn` |
| 防火墙/包管理 | `luci-app-firewall / luci-app-package-manager` | 自带 | 对应 `luci-i18n-*-zh-cn` |

**Lucky 小满版本处理（不写死 3.8.1）**
- 版本模块对照（lucky666.cn）共 7 版；小满 = 基础 11 项 + 存储管理/FTP/WebDAV/网络唤醒/Web终端/Passkey/LuckyID/Coraza WAF/gRPC反代/DLNA/Cloudflare Tunnel/FRP/SMB，**不含** FileBrowser/Rclone/Docker 管理。
- `release.66666.host` 根目录可解析到 `v2.27.2 / v3.7.1 / v3.8.0 / v3.8.1` 等；`Roc-script.sh` 用 `sort -Vru` 取最新，拼 `v<版本>/<版本>_xiaoman/lucky_<版本>_Linux_arm64_xiaoman.tar.gz`（已核验 3.8.1 目录内确实存在该文件），并动态改写 `lucky/Makefile` 的 `PKG_VERSION / PKG_SOURCE / PKG_SOURCE_URL`，`PKG_HASH:=skip`，预下载到 `dl/`。
- 配套包：`v<版本>/apk/` 下有 `luci-app-lucky-*.apk`、`luci-i18n-lucky-zh-cn-*.apk`、`apk/xiaoman/aarch64_cortex-a53/lucky-<版本>-r1.apk`；脚本动态核验，但不混装预编译 apk（避免与源码包重复），LuCI 配套包由 `gdy666/luci-app-lucky` 源码编译（与发布站 apk 同源）。
- **不重复**：按小满模块表排除 `ddns / acme / wol / frpc / frps / samba4 / hd-idle / diskman / openlist2 / autoreboot / watchcat / uhttpd` 等。两处显式例外：① ttyd 是第 4 条明确要求的系统终端，保留，未另装 Web 终端插件；② UPnP 是自动端口映射协议，与 Lucky 手动端口转发规则不同，按第 7 条保留。

---

## 四、依赖与冲突核查

- **OpenClash 官方 Makefile 依赖**：`dnsmasq-full +bash +curl +ca-bundle +ip-full +ruby +ruby-yaml +kmod-tun +unzip`；`PACKAGE_firewall4` 下自动选 `kmod-nft-tproxy / dnsmasq_full_nftset`，另需 `kmod-inet-diag / luci-compat`。General.config 已全部提供，并关掉 `RUBY_ENABLE_YJIT` 防 Rust host 编译失败。
- **dnsmasq 去重**：`CONFIG_PACKAGE_dnsmasq=n` + `dnsmasq-full=y`，避免两个 DNS 服务冲突。
- **防火墙**：统一 `firewall4`（nftables），OpenClash 走 nftables 模式；不引入 iptables 系代理。
- **UPnP**：`miniupnpd` 由 immortalwrt/packages master 取，实际产出 `miniupnpd-nftables`，与 firewall4 一致。
- **NSS**：只裁 `kmod-qca-nss-drv-wifi-meshmgr`（WiFi），其余 NSS 包与 `sqm-scripts-nss=n` 不冲突。
- **Lucky / 集客 AC**：均为预编译二进制包，无需 Go；已删除原脚本里无条件的 `lang/golang` 覆盖，避免计划外依赖。
- **上一版构建日志**：`luci-app-lucky` 声明的旧 `luci-lib-*` 依赖为历史 LuCI 兼容项，由 `luci-compat` 兜底，不致命；上一版已成功出包。
- **排除项**：PassWall/PassWall2、smartdns、banIP、arpbind、oaf、sqm、adguard 类、文件服务类等计划外插件均 `=n`。

---

## 五、引用链接 / 上游仓库核验

- 已用 GitHub API 逐项核验下列仓库分支均可用（200；301 为 GitHub 自动重定向，`git ls-remote` 可正常解析）：
  - `laipeng668/LibWrt @ 25.12-nss`、`laipeng668/immortalwrt @ openwrt-25.12`、`laipeng668/openwrt-6.x`（301→LibWrt，本分支工作流已直接用规范名 `LibWrt.git`）
  - feeds：`laipeng668/nss-packages @ NSS-LibWrt`、`qosmio/sqm-scripts-nss`（301 但可 clone）、`immortalwrt/packages @ openwrt-25.12/master`、`immortalwrt/luci @ openwrt-25.12/master`、`openwrt/routing|telephony|video @ openwrt-25.12`
  - 按需克隆源：`laipeng668/packages @ master|aria2|nginx|frp-binary`、`laipeng668/luci @ master|frp`、`laipeng668/luci-app-gecoosac @ main`、`laipeng668/luci-app-openlist2 @ main`、`gdy666/luci-app-lucky @ main`、`vernesong/OpenClash @ master`（官方库，未归档，2026-12-02 仍在推）、`eamonxg/luci-theme-aurora @ master`、`eamonxg/luci-app-aurora-config @ master`、`jerrykuku/* @ master`
- `keys/openwrt-build-system-1D53D1877742E911.asc` 主指纹经 gpg 读取得 `8A8BC12F46B836C0F9CDB36F1D53D1877742E911`，与 README 声明一致。
- `downloads.openwrt.org` 为 SDK 编译用（已随 `Build-Packages` 删除，本分支不引用）；沙盒对站点根返回 403 属站点策略，不影响本固件编译。
- 已修正：`Roc-script.sh` 固件署名链接、README 的 Releases / LibWrt / issues / `openwrt-6.x` 链接改指向本 fork 与现行仓库。
- 参考依据：仓库 README、`configs/*`、`.github/workflows/*`、`scripts/Roc-script.sh`、LibWrt `target/linux/qualcommax/*`、laipeng668 issue #166、lucky666.cn 版本模块对照、release.66666.host 文件服务、恩山/少数派关于 96M U-Boot 与 512M 硬改的资料、其它作者 ZN-M2 无 WiFi 配置。

---

## 六、本分支文件变更

- 保留：`Build-OpenWrt.yml`（含 `lucky_version` 输入透传）、`Roc-script.sh`、`General.config`、`ZN-M2.NoWiFi.config`、`README.md`、`BUILD_REPORT.md`、`keys/`、`Homepage.png`、`LICENSE`、`.gitattributes`
- 新增：`ZN-M2-NoWiFi-Final.yml`、`BUILD_REPORT.md`、本分支
- 删除：其它机型/软件包工作流与配置、`SDK-script.sh`、`diagnose/`、临时诊断/审计脚本
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、DEFAULT_PACKAGES 去 WiFi、`Device/zn_m2` 包清空、Aurora 默认主题、Lucky 小满动态版本与配套包核验、OpenClash 官方 master、feeds 更新安装。

---

## 七、触发编译

核查报告已随本分支提交；随后通过 GitHub Actions API 对 `zn-m2-nowifi-aurora-final` 分支触发 `.github/workflows/ZN-M2-NoWiFi-Custom.yml`（显示名 `ZN-M2-NoWiFi-Final`，注册 ID `438988832`），输入 `lucky_version=auto`。编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-Final` Tag。
