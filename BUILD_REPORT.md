# 兆能 M2 无 WiFi 满血 NSS 固件 · 需求核查报告

- **操作分支**：`zn-m2-nowifi-nss-passwall2`（新建，基于 `zn-m2-nowifi-nss-aurora` 的 `b6c8c66`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss`（已拉取并阅读 `feeds.conf.default`、`target/linux/qualcommax/*`、`scripts/feeds` 等）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`，仅 `workflow_dispatch`，**push 不会触发编译**
- **Release Tag / 产物前缀**：`ZN-M2-NoWiFi-FullNSS`
- **当前状态**：本分支只做「Nikki 及其配套 → 精简 PassWall2」替换，其余 12 条要求沿用已编译验证过的实现；配置、脚本、核查报告已提交；**未触发任何编译**，等检查确认后再手动运行。

---

## 一、12 条要求逐条核查

| # | 要求 | 落实方式 | 结论 |
|---|---|---|---|
| 1 | 完全不要 WiFi；q6_region 缩到 16M | `ZN-M2.NoWiFi.config` 把 `kmod-ath11k*`、`ath11k-firmware-*`、`ipq-wifi-zn_m2`、`wpad-*`、`hostapd-common`、`kmod-ath/mac80211/cfg80211`、`iw`、`wireless-regdb`、`wifi-scripts`、`kmod-qca-nss-drv-wifi-meshmgr` 全设 `=n`，并按仓库 `JDCloud.NoWiFi.config` 写法用 `-包名` 剔除机型包；`Roc-script.sh` 另从 `target/linux/qualcommax/Makefile` 的 `DEFAULT_PACKAGES` 裁掉 `wpad-openssl/kmod-ath11k*/wifi-meshmgr`、清空 `Device/zn_m2` 的 `DEVICE_PACKAGES`、把 `ipq6000-m2.dts` 的 `&wifi` 改为 `status="disabled"`；`ipq6018-512m.dtsi` 的 `q6_region` 由 `0x3700000`(55MB) 改为 `0x01000000`(16MB) | ✅ 已在真实上游文件副本上模拟执行脚本片段验证：四处改动均命中，无残留 WiFi 默认包 |
| 2 | 满血 NSS，排除 WiFi 部分 | `DEFAULT_PACKAGES` 中 17 个 `kmod-qca-nss-drv-*` 连同 `kmod-qca-nss-ecm`、`kmod-qca-nss-dp`、`kmod-nss-ifb` 全部保留，仅剔除 `wifi-meshmgr`；`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`（沿用本仓库 `IPQ60XX.config` 写法，非 WiFi 特性全部可用） | ✅ |
| 3 | USB3.0 挂 U 盘 | LibWrt `ipq6018-common.dtsi` 已把 `&usb2/&usb3/&ssphy_0/&qusb_phy_0/1` 设为 `okay`；配置补 `kmod-usb3`、`kmod-usb-dwc3(-qcom)`、`kmod-usb-storage(-extras/-uas)`、`block-mount`、`kmod-fs-vfat/exfat/ntfs3/ext4/f2fs`、`kmod-nls-cp437/iso8859-1/utf8/cp936`、`dosfstools`、`exfat-mkfs`、`exfat-fsck`、`usbutils/lsblk/blkid/fdisk/e2fsprogs/fstrim/hdparm` | ✅ 挂载页由 `block-mount + luci-mod-system` 提供，未装 diskman（与小满存储管理重复） |
| 4 | ttyd 终端 + 配置/调试工具 | `ttyd + luci-app-ttyd + luci-i18n-ttyd-zh-cn`；工具 `tmux/btop/nano-full/curl/ca-bundle/tcpdump/iperf3/ethtool/ip-full/coremark/usbutils/lsblk/blkid/fdisk/cfdisk/sgdisk/e2fsprogs/tune2fs/fstrim/hdparm/dmesg/mtr-nojson/nssinfo`（按要求用 btop 替换 htop；`btop` 来自 `immortalwrt/packages@openwrt-25.12` 的 `admin/btop` 1.4.7，依赖 `+libstdcpp` 由构建系统自动带入） | ✅ 各包已逐一在上游 feed / LibWrt `package/utils` 中核对定义存在 |
| 5 | Aurora 主题、全部插件有 LuCI 页、全简体中文 | `luci-theme-aurora + luci-app-aurora-config + luci-i18n-aurora-config-zh-cn`；默认主题由主题包自带 `30_luci-theme-aurora` 设置（带 `PKG_UPGRADE` 判断与 `luci.themes.Aurora` 检查），本分支不重复注入 uci-defaults；`CONFIG_LUCI_LANG_zh_Hans=y`、`zh_Hant` 关闭，`luci-i18n-base-zh-cn` 及各插件 zh-cn 语言包逐一显式开启 | ✅ 见第三节 |
| 6 | 齐全基本网络功能 | `ppp/ppp-mod-pppoe/luci-proto-ppp/luci-proto-ipv6/odhcp6c/odhcpd-ipv6only/firewall4/dnsmasq-full/ip-full/kmod-nft-tproxy/kmod-nft-socket/kmod-tun/kmod-inet-diag/kmod-dummy/uclient-fetch/ucode` + NSS 默认包带来的 PPPoE/GRE/L2TPv2/PPTP/VXLAN/VLAN/Bridge/MAP-T/TUN6RD/TUNIPIP6/MATCH/MIRROR/IGS/Qdisc | ✅ |
| 7 | mosdns / PassWall2（精简）/ hostupdater / upnp / 集客AC / wireguard / nlbwmon / kms / lucky 小满 | 见第三节、第八节；mosdns 官方 `v5`、PassWall2 官方 `main`（核心与 geo 不进固件）、hostupdater 官方 `main`、Lucky 小满动态最新版不写死版本号 | ✅ |
| 8 | 常用配置维护测试 | `luci-app-firewall`、`luci-app-package-manager`、`luci-app-cpufreq`（target 默认包）及第 4 条工具集；`iperf3/tcpdump/mtr/ethtool/coremark` 覆盖测速、抓包、路由与 CPU 基准 | ✅ |
| 9 | 性能/稳定/降体积/不冗余/不阉割 | `CONFIG_CCACHE=y`、`zram-swap + LZ4`、`autocore`；`dnsmasq=n + dnsmasq-full=y` 去重；不编译 WiFi、不编译 PassWall（1 代）/OpenClash/Aria2/nginx/DDNS/ACME/WoL/FRP/Samba/OpenList2 等计划外或与小满重复的包；`CONFIG_RUBY_ENABLE_YJIT` 不再需要（未启用 OpenClash/ruby）；保留 `laipeng668/packages@master` 的 Go 1.27 覆盖是因为 mosdns v5 需要 Go 源码编译，非计划外添加（Nikki 的 mihomo/yq 已随 Nikki 移除） | ✅ 保留 golang/host 仅参与编译，不进固件 |
| 10 | 剔除其它机型 | 仅 `CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_zn_m2=y`；删除 `JDCloud*.config`、`IPQ60XX.config`、`IPQ807X.config`、`x86-64.config`、`Packages.config` 及 8 个其它机型/软件包工作流、`Trigger-All-Workflows.yml`、`SDK-script.sh`；只保留 `Build-OpenWrt.yml` 与本专用工作流 | ✅ |
| 11 | 依赖项与冲突检查 | 见第四节 | ✅ |
| 12 | 引用链接 / 包管理内置上游 | 见第五节 | ✅ |

---

## 二、硬件改动对应处理

- **512M 内存硬改**：`ipq6000-m2.dts` → `ipq6000-cmiot.dtsi` 已无条件 `#include "ipq6018-512m.dtsi"`。故不启用 `CONFIG_ATH11K_MEM_PROFILE_512M`（那是 ath11k 驱动内存档，WiFi 已整体移除）。
- **USB3.0 硬改**：在 DTS 已启用的基础上补齐内核驱动、文件系统与挂载/格式化工具。
- **96M 大分区 U-Boot**：本机型走 `Device/UbiFit`，UBI 卷自动适配 MTD 分区，**不写死** `CONFIG_TARGET_ROOTFS_PARTSIZE`。

---

## 三、插件来源 / LuCI 页面 / 简体中文

| 插件 | 包与来源 | LuCI 页面 | 简体中文 |
|---|---|---|---|
| mosdns | `mosdns + luci-app-mosdns + geo2txt`（`sbwml/luci-app-mosdns@v5` 官方）；**`v2ray-geoip`/`v2ray-geosite` 不编译进固件**，由 mosdns 运行时下载最新版到 `/usr/share/v2ray`，`geo2txt` 解包成 `/var/mosdns/*.txt` | `luci-app-mosdns` | `luci-i18n-mosdns-zh-cn` |
| PassWall2（精简） | `luci-app-passwall2 + luci-i18n-passwall2-zh-cn`，官方 `Openwrt-Passwall/openwrt-passwall2@main`（配套包仓库 `openwrt-passwall-packages@main`）；`Nftables_Transparent_Proxy=y` 保留透明代理，全部 `INCLUDE_*`/Haproxy/iptables 透明代理 `=n`；**xray-core / sing-box / geoview 与 geo 数据库都不编译进固件**，核心在 LuCI「App Update」在线安装 | `luci-app-passwall2`（含「App Update」页） | `luci-i18n-passwall2-zh-cn` |
| hostupdater | `hostupdater`，`GxxkX/hostupdater@main` | 包内自带 LuCI 页面 | 包内 `hostupdater.zh-cn.lmo` |
| UPnP | `miniupnpd-nftables + luci-app-upnp` | `luci-app-upnp` | `luci-i18n-upnp-zh-cn` |
| 集客 AC | `gecoosac + luci-app-gecoosac`（`laipeng668/luci-app-gecoosac@main`） | `luci-app-gecoosac` | `luci-i18n-gecoosac-zh-cn` |
| WireGuard | `wireguard-tools + kmod-wireguard + luci-proto-wireguard` | 网络-接口协议页 | `luci-i18n-base-zh-cn` 覆盖 |
| nlbwmon | `nlbwmon + luci-app-nlbwmon` | `luci-app-nlbwmon` | `luci-i18n-nlbwmon-zh-cn` |
| KMS | `vlmcsd + luci-app-vlmcsd` | `luci-app-vlmcsd` | `luci-i18n-vlmcsd-zh-cn` |
| Lucky 小满 | `lucky`（动态小满二进制）`+ luci-app-lucky + luci-i18n-lucky-zh-cn`（`gdy666/luci-app-lucky@main`） | `luci-app-lucky` | `luci-i18n-lucky-zh-cn` |
| ttyd | `ttyd + luci-app-ttyd` | `luci-app-ttyd` | `luci-i18n-ttyd-zh-cn` |
| Aurora | `luci-theme-aurora + luci-app-aurora-config` | `luci-app-aurora-config` | `luci-i18n-aurora-config-zh-cn` |
| 防火墙/包管理/CPU | `luci-app-firewall / luci-app-package-manager / luci-app-cpufreq` | 自带 | 对应 `luci-i18n-*-zh-cn` |

**Lucky 小满版本与配套软件包（不写死 3.8.1）**
- 版本模块对照（`lucky666.cn/docs/build-variants`）确认「小满」= 基础 11 项 + 存储管理/FTP/WebDAV/网络唤醒/Web终端/原生Passkey/LuckyID/Coraza WAF/gRPC反代/DLNA/Cloudflare Tunnel/FRP/SMB，**不含** FileBrowser/Rclone/Docker 管理，与万吉、Lucky 标准版均不同。
- `release.66666.host` 根目录列表用 `v([0-9]+\.[0-9]+\.[0-9]+)(?![0-9A-Za-z])` 解析稳定版并倒序取最新（已验证可排除 `v3.10.0beta`），当前解析结果为 `3.8.1`，与用户所述一致；拼 `v<版本>/<版本>_xiaoman/lucky_<版本>_Linux_arm64_xiaoman.tar.gz` 逐个候选尝试下载，成功即用。已核验 `v3.8.1/3.8.1_xiaoman/` 下确有该 arm64 文件（19.50 MiB）与 `checksums.txt`。
- `Roc-script.sh` 动态改写 `lucky/Makefile` 的 `PKG_VERSION / PKG_SOURCE / PKG_SOURCE_URL / PKG_HASH`（取到 64 位 sha256 就本地核对，否则 `skip`），并预下载到 `dl/`。已用真实 `lucky/Makefile` 副本模拟验证改写结果正确。
- 配套软件包：`v<版本>/apk/` 下有 `luci-app-lucky-3.0.0-r31.apk`、`luci-i18n-lucky-zh-cn-*.apk`，`apk/xiaoman/aarch64_cortex-a53/` 下有 `lucky-<版本>-r1.apk`。脚本动态核验这些目录/文件可用；**固件的 LuCI 配套包由 `gdy666/luci-app-lucky` 源码随固件编译**（与发布站 apk 同源），不混装预编译 apk，避免包级重复。
- **不与小满重复**：按模块对照表排除 `ddns/acme/wol/frpc/frps/samba4/hd-idle/diskman/openlist2/autoreboot/watchcat/uhttpd` 等。两处显式例外：① `ttyd` 是第 4 条明确要求的系统终端，保留，未另装 Web 终端插件；② `UPnP` 是自动端口映射协议，与小满手动端口转发规则不同，按第 7 条保留。

---

## 四、依赖与冲突核查

- **mosdns / geo 规则库**：官方 `luci-app-mosdns` 的 `LUCI_DEPENDS` 用 `+` 强选 `v2ray-geoip`/`v2ray-geosite`，脚本在克隆后精确删掉这两个 token（并校验结果），`General.config` 同步设 `=n`，否则 `make defconfig` 会重新选中并把旧版 `.dat` 打进固件；去掉后依赖为 `+mosdns +uclient-fetch +geo2txt +ucode`（`geo2txt` 是解包工具，必须保留）。运行时 `mosdns.uc update` 从 Loyalsoldier 的 latest release 下载 `geoip.dat`/`geosite.dat`（带 sha256 校验）到 `/usr/share/v2ray`，`/etc/config/mosdns` 的 `geo_auto_update` 默认 `0` 未改动，用户按需开启或手动执行更新；`mosdns/geo2txt` 为 Go 源码包，需要 `golang/host`，故保留仓库原本的 `laipeng668/packages@master` golang 覆盖（Go 1.27，与 mosdns 官方 `release-build.yml` 使用的 `go1.27` SDK 一致）。feed 自带 Go 1.26 已核验不够用。
- **PassWall2（精简）与核心不进固件**：官方 `luci-app-passwall2/Makefile` 的 `LUCI_DEPENDS` 用 `+` 强选 `+geoview +v2ray-geoip +v2ray-geosite`，`Basic Core` 是非 optional `choice` 且 aarch64 默认 `Basic_Core_All`，用 4 条 `select PACKAGE_xray-core / PACKAGE_sing-box` 强制选中核心；Kconfig 的 `select` 会覆盖 `.config` 里的 `=n`，比 `+` 依赖更硬，所以**只在 config 里写 `=n` 无效**。`Roc-script.sh` 在克隆后精确删除 geo 依赖整行、choice 内 4 条 select 与 `select PACKAGE_nftables`（LibWrt 无 `PACKAGE_nftables` 符号，固件已由 `nftables-json` 提供 `/usr/sbin/nft`），并做残留检查 + 期望行校验；已在真实上游 Makefile 副本上模拟执行验证四处改动全命中、Makefile 语法完好。之后 `CONFIG_PACKAGE_xray-core=n`、`sing-box=n`、`geoview=n` 与 geo 两包 `=n` 才不会被 `make defconfig` 拉回。
- **PassWall2 精简口径**：`Nftables_Transparent_Proxy=y`（firewall4 下必需，其 `select` 带来的 `chinadns-ng`、`kmod-nft-socket/tproxy/nat`、`dnsmasq_full_nftset` 与现状一致，其中 `kmod-nft-*`、`dnsmasq_full_nftset`、`nftables-json` 本来就在固件里）；`Iptables_Transparent_Proxy=n` 避免引入整套 iptables；`INCLUDE_Haproxy` / `INCLUDE_Shadowsocks_Rust_Client/Server` / `INCLUDE_ShadowsocksR_Libev_Client/Server` / `INCLUDE_Simple_Obfs` / `INCLUDE_V2ray_Plugin` 全 `=n`（aarch64 上默认 y，属计划外添加）；`CONFIG_PACKAGE_haproxy=n` 双保险。`LUCI_DEPENDS` 保留的 `coreutils-base64/-nohup`、`lyaml`、`tcping`、`unzip`、`luci-lib-jsonc`、`resolveip` 是 LuCI 页面与在线更新流程的功能依赖，其中多数已在固件内，不属冗余。
- **Nikki 及其配套**：`nikki / luci-app-nikki / luci-i18n-nikki-zh-cn / mihomo-meta / mihomo-alpha / yq` 全部 `=n`；脚本里的 `src-git nikki` 追加与 `feeds/nikki` 克隆条件块已整体删除，不再引用 `nikkinikki-org`。`kmod-tun / kmod-inet-diag / kmod-dummy` 保留（通用网络/诊断模块，属第 6 条基本网络功能，不随 Nikki 移除，避免为精简阉割功能）。
- **DNS 链**：`dnsmasq=n + dnsmasq-full=y` 避免双 DNS 服务；mosdns 默认 `enabled=0`、监听 `5335`，不会抢占 53 端口，启用后由 dnsmasq 转发到 5335。`Nftables_Transparent_Proxy` 通过 `select` 带入的 `chinadns-ng` 是 PassWall2 透明代理的国内/国外 DNS 分流器，由 PassWall2 脚本按需拉起、不与 mosdns 抢 5335；`CONFIG_PACKAGE_dnsmasq_full_nftset=y` 当前固件本就开启，不新增包。**两者同开时的转发链未经实编译/实机验证**，见第八节风险提示。
- **防火墙**：统一 `firewall4` / nftables；`miniupnpd-nftables` 为默认变体，显式 `miniupnpd-iptables=n`；不引入 iptables 系代理（PassWall / OpenClash 均 `=n`）。
- **NSS**：只裁 `kmod-qca-nss-drv-wifi-meshmgr`（WiFi）；`CONFIG_PACKAGE_sqm-scripts-nss=n` 与 NSS 驱动不冲突。
- **hostupdater / 集客 AC / Lucky**：hostupdater 依赖 `+curl +ca-bundle +luci-base +luci-compat`（已给）；集客 AC 的 `LUCI_EXTRA_DEPENDS:=gecoosac (>=2.2.20251015)` 由同仓库 `gecoosac` 的 `2.2.20251015-5` 满足；`luci-app-lucky` 声明的旧 `luci-lib-*` 依赖由 `luci-compat` 兜底。
- **配置自身**：两个配置文件共 195 个显式符号（117 个 `=y`、77 个 `=n`、1 个字符串值），无重复符号、无同名 `=y` 与 `=n` 冲突；`package_enabled` 的 27 个条件块逐个比对，实际触发 10 个，其中 `if package_enabled luci-app-passwall luci-app-passwall2` 与 `if package_enabled luci-app-passwall2` 因 `luci-app-passwall2=y` 激活，会按需删除 feeds 自带核心库（含 `v2ray-geodata`）并克隆 `openwrt-passwall-packages@main` 与 `openwrt-passwall2@main`；Nikki 条件块已删除，不再激活。

---

## 五、引用链接 / 上游仓库核验

- `git ls-remote` 逐项核验下列仓库与分支均存在：
  - 源码 `laipeng668/LibWrt@25.12-nss`；LibWrt `feeds.conf.default` 的全部 7 个 feed：`laipeng668/nss-packages@NSS-LibWrt`、`qosmio/sqm-scripts-nss`（默认 `main`）、`immortalwrt/packages@openwrt-25.12`、`immortalwrt/luci@openwrt-25.12`、`openwrt/routing|telephony|video@openwrt-25.12`
  - 脚本按需克隆：`laipeng668/packages@master`、`immortalwrt/packages@master`、`immortalwrt/luci@master`、`sbwml/luci-app-mosdns@v5`、`Openwrt-Passwall/openwrt-passwall2@main`、`Openwrt-Passwall/openwrt-passwall-packages@main`、`GxxkX/hostupdater@main`、`gdy666/luci-app-lucky@main`、`laipeng668/luci-app-gecoosac@main`、`eamonxg/luci-theme-aurora@master`、`eamonxg/luci-app-aurora-config@master`，以及仓库原有的 `jerrykuku/*`、`vernesong/OpenClash`、`laipeng668/luci-app-openlist2`、`NONGFAH/luci-app-athena-led` 等（本配置未启用，但链接仍有效）
- 网页链接：本 fork 仓库/Releases、`laipeng668/LibWrt`、`laipeng668/immortalwrt`、`haiibo/OpenWrt`、`openwrt/keyring` 及各插件 GitHub 仓库均返回 200；`lucky666.cn/docs/build-variants` 与 `release.66666.host/` 已通过页面读取确认内容可用（版本对照表、目录列表、apk 配套包均已核对），沙盒出口对其 curl 返回 403 属访问策略，不影响 GitHub Actions 构建；YouTube 教程与恩山帖子同样为沙盒策略 403，仅作资料链接保留。
- **包管理内置上游**：原 `Build-Packages` / `SDK-script.sh` 引用的 `downloads.openwrt.org` 与 `openwrt/keyring` 已随这两个文件一同删除，本分支不再引用；`keys/openwrt-build-system-1D53D1877742E911.asc` 经 `gpg --show-keys` 读得主指纹 `8A8BC12F46B836C0F9CDB36F1D53D1877742E911`，与原 README 声明一致。
- README 指向旧仓库的 Releases / LibWrt / `openwrt-6.x` 链接已改指本 fork 与现行仓库；`Roc-script.sh` 的固件署名链接改指 `Wu140360/openwrt-ci-roc/releases`。

---

## 六、本分支文件变更

- 新增：`configs/ZN-M2.NoWiFi.config`、`.github/workflows/ZN-M2-NoWiFi-Custom.yml`、`BUILD_REPORT.md`
- 修改：`configs/General.config`、`scripts/Roc-script.sh`、`.github/workflows/Build-OpenWrt.yml`（仅增加 `lucky_version` 输入透传）、`README.md`
- 删除：其它机型/软件包配置与工作流、`scripts/SDK-script.sh`
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 由主题包自带 uci-defaults 设为默认、golang 覆盖、mosdns LUCI_DEPENDS 去掉 geo 数据库强依赖、**PassWall2 Makefile 去 geo 强依赖与核心 select**、mosdns/PassWall2/hostupdater 官方源拉取、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

---

## 七、触发编译（当前未执行）

确认无误后，在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，分支选 `zn-m2-nowifi-nss-passwall2`，`lucky_version` 保持 `auto` 即可。
编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-FullNSS` Tag，含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。

---

## 八、本分支相对 `zn-m2-nowifi-nss-aurora` 的替换说明

| 项 | `zn-m2-nowifi-nss-aurora`（已编译三版） | 本分支 `zn-m2-nowifi-nss-passwall2` |
|---|---|---|
| 代理 | Nikki + `mihomo-meta` + `yq`，`src-git nikki` feed | `luci-app-passwall2`（精简）+ 简体中文；Nikki 全家与 `yq` 全 `=n`；Nikki feed 块删除 |
| 核心 | `mihomo-meta` 编译进固件 | `xray-core` / `sing-box` / `geoview` 全 `=n`，在 LuCI「服务 → PassWall2 → App Update」按官方流程在线下载到 `/usr/bin/` |
| geo 规则库 | 已剔除（`v2ray-geoip/geosite=n`，mosdns 运行时下载） | 继续保持剔除，并额外去掉 PassWall2 的 `+geoview +v2ray-geoip +v2ray-geosite` 强选；`geo2txt` 保留 |
| 脚本 | mosdns Makefile 去 `+v2ray-*` 强依赖 | 新增 PassWall2 Makefile 改写：删 geo 依赖整行、删 choice 内 4 条核心 select、删 `select PACKAGE_nftables`，含残留与期望行双重校验 |
| 精简 | — | 全部 `INCLUDE_*`、`haproxy`、`Iptables_Transparent_Proxy` 设 `=n`；只留 LuCI 页面 / 中文 / Nftables 透明代理 |
| 第三方源 | 10 个（含 `OpenWrt-nikki`） | 10 个（去掉 `OpenWrt-nikki`，新增 `openwrt-passwall2` 与 `openwrt-passwall-packages`），均由 `third-party-sources.txt` 记录实际 commit |

**核心在线安装路径（官方源码核对）**：控制器 `luasrc/controller/passwall2.lua` 注册 `admin/services/passwall2/app_update`（标题 `App Update`，`app_version.htm` 提供检查/强制/点击更新）；`luasrc/passwall2/com.lua` 的 `order = { geoview, xray, sing-box }` 定义各组件 `repo` / `get_url`（`openwrt-passwall-packages` 的 `api-cache` release JSON）/ `default_path`（`/usr/bin/*`）/ 架构 `file_tree`；`com_update` 按 `download → extract → move` 调 `api.lua` 的 `to_download / to_extract / to_move`，xray/sing-box 用 `tar -zxf` 解包并 `mv` 到 `/usr/bin/`，`to_move` 用 `get_app_version` 校验架构匹配；页面可设 `gh_proxy_url` 走 GitHub 代理。

**预期体积**（上一轮按真实 apk 解包 + xz/256K squashfs 仿真测算，非本分支实编译值）：现版 65.41 MiB；本分支精简口径约 47.4 MiB（−18.0 MiB），主要来自移除 `mihomo-meta` 15.12 MiB 与 `yq` 3.75 MiB，新增仅 LuCI+中文+`chinadns-ng`+`tcping`+少量小依赖约 0.85 MiB；`factory.ubi` 约 50 MiB，远低于 96MB 大分区。

**风险 / 需你知悉**
1. 核心与 geoview 不在固件内：首次开机到在 LuCI 装完核心前，PassWall2 节点不可用；**每次 sysupgrade 升级固件后需重新在线安装一次**（二进制落在 overlay 可写区）；在线安装需 GitHub 可达，页面可设代理。
2. `Basic Core` choice 非 optional，`make defconfig` 仍会选中一档（Kconfig 语义），但脚本已删掉对应 select，核心包不会被拉回；`General.config` 里三档写 `=n` 是意图声明。
3. `chinadns-ng` 与 mosdns 的 DNS 转发链未经实编译/实机验证；建议启用 PassWall2 透明代理后核对两者分流与 53/5335 端口归属。
4. 本分支**未触发编译**，以上体积是测算值；精确字节数需实编译产物核查。
