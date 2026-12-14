# 兆能 M2 无 WiFi 满血 NSS 固件 · 需求核查报告

- **操作分支**：`zn-m2-nowifi-nss-aurora`（新建，基于 `Wu140360/openwrt-ci-roc` master `b02bc67`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss`（已拉取并阅读 `feeds.conf.default`、`target/linux/qualcommax/*`、`scripts/feeds` 等）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`，仅 `workflow_dispatch`，**push 不会触发编译**
- **Release Tag / 产物前缀**：`ZN-M2-NoWiFi-FullNSS`
- **当前状态**：本分支此前已编译并核查三版产物（现 Release `ZN-M2-NoWiFi-FullNSS`）；本轮按追加需求做「geo 单一数据源引用给 Nikki」改动，**本轮未触发编译**，改后需重新编译才生效。

---

## 一、12 条要求逐条核查

| # | 要求 | 落实方式 | 结论 |
|---|---|---|---|
| 1 | 完全不要 WiFi；q6_region 缩到 16M | `ZN-M2.NoWiFi.config` 把 `kmod-ath11k*`、`ath11k-firmware-*`、`ipq-wifi-zn_m2`、`wpad-*`、`hostapd-common`、`kmod-ath/mac80211/cfg80211`、`iw`、`wireless-regdb`、`wifi-scripts`、`kmod-qca-nss-drv-wifi-meshmgr` 全设 `=n`，并按仓库 `JDCloud.NoWiFi.config` 写法用 `-包名` 剔除机型包；`Roc-script.sh` 另从 `target/linux/qualcommax/Makefile` 的 `DEFAULT_PACKAGES` 裁掉 `wpad-openssl/kmod-ath11k*/wifi-meshmgr`、清空 `Device/zn_m2` 的 `DEVICE_PACKAGES`、把 `ipq6000-m2.dts` 的 `&wifi` 改为 `status="disabled"`；`ipq6018-512m.dtsi` 的 `q6_region` 由 `0x3700000`(55MB) 改为 `0x01000000`(16MB) | ✅ 已在真实上游文件副本上模拟执行脚本片段验证：四处改动均命中，无残留 WiFi 默认包 |
| 2 | 满血 NSS，排除 WiFi 部分 | `DEFAULT_PACKAGES` 中 17 个 `kmod-qca-nss-drv-*` 连同 `kmod-qca-nss-ecm`、`kmod-qca-nss-dp`、`kmod-nss-ifb` 全部保留，仅剔除 `wifi-meshmgr`；`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`（沿用本仓库 `IPQ60XX.config` 写法，非 WiFi 特性全部可用） | ✅ |
| 3 | USB3.0 挂 U 盘 | LibWrt `ipq6018-common.dtsi` 已把 `&usb2/&usb3/&ssphy_0/&qusb_phy_0/1` 设为 `okay`；配置补 `kmod-usb3`、`kmod-usb-dwc3(-qcom)`、`kmod-usb-storage(-extras/-uas)`、`block-mount`、`kmod-fs-vfat/exfat/ntfs3/ext4/f2fs`、`kmod-nls-cp437/iso8859-1/utf8/cp936`、`dosfstools`、`exfat-mkfs`、`exfat-fsck`、`usbutils/lsblk/blkid/fdisk/e2fsprogs/fstrim/hdparm` | ✅ 挂载页由 `block-mount + luci-mod-system` 提供，未装 diskman（与小满存储管理重复） |
| 4 | ttyd 终端 + 配置/调试工具 | `ttyd + luci-app-ttyd + luci-i18n-ttyd-zh-cn`；工具 `tmux/btop/nano-full/curl/ca-bundle/tcpdump/iperf3/ethtool/ip-full/coremark/usbutils/lsblk/blkid/fdisk/cfdisk/sgdisk/e2fsprogs/tune2fs/fstrim/hdparm/dmesg/mtr-nojson/nssinfo`（按要求用 btop 替换 htop；`btop` 来自 `immortalwrt/packages@openwrt-25.12` 的 `admin/btop` 1.4.7，依赖 `+libstdcpp` 由构建系统自动带入） | ✅ 各包已逐一在上游 feed / LibWrt `package/utils` 中核对定义存在 |
| 5 | Aurora 主题、全部插件有 LuCI 页、全简体中文 | `luci-theme-aurora + luci-app-aurora-config + luci-i18n-aurora-config-zh-cn`；默认主题由主题包自带 `30_luci-theme-aurora` 设置（带 `PKG_UPGRADE` 判断与 `luci.themes.Aurora` 检查），本分支不重复注入 uci-defaults；`CONFIG_LUCI_LANG_zh_Hans=y`、`zh_Hant` 关闭，`luci-i18n-base-zh-cn` 及各插件 zh-cn 语言包逐一显式开启 | ✅ 见第三节 |
| 6 | 齐全基本网络功能 | `ppp/ppp-mod-pppoe/luci-proto-ppp/luci-proto-ipv6/odhcp6c/odhcpd-ipv6only/firewall4/dnsmasq-full/ip-full/kmod-nft-tproxy/kmod-nft-socket/kmod-tun/kmod-inet-diag/kmod-dummy/yq/uclient-fetch/ucode` + NSS 默认包带来的 PPPoE/GRE/L2TPv2/PPTP/VXLAN/VLAN/Bridge/MAP-T/TUN6RD/TUNIPIP6/MATCH/MIRROR/IGS/Qdisc | ✅ |
| 7 | mosdns / Nikki / hostupdater / upnp / 集客AC / wireguard / nlbwmon / kms / lucky 小满 | 见第三节；mosdns 官方 `v5`、Nikki 官方 `main`、hostupdater 官方 `main`、Lucky 小满动态最新版不写死版本号 | ✅ |
| 8 | 常用配置维护测试 | `luci-app-firewall`、`luci-app-package-manager`、`luci-app-cpufreq`（target 默认包）及第 4 条工具集；`iperf3/tcpdump/mtr/ethtool/coremark` 覆盖测速、抓包、路由与 CPU 基准 | ✅ |
| 9 | 性能/稳定/降体积/不冗余/不阉割 | `CONFIG_CCACHE=y`、`zram-swap + LZ4`、`autocore`；`dnsmasq=n + dnsmasq-full=y` 去重；不编译 WiFi、不编译 PassWall/OpenClash/Aria2/nginx/DDNS/ACME/WoL/FRP/Samba/OpenList2 等计划外或与小满重复的包；`CONFIG_RUBY_ENABLE_YJIT` 不再需要（未启用 OpenClash/ruby）；保留 `laipeng668/packages@master` 的 Go 1.27 覆盖是因为 mosdns/Nikki/yq 确实需要 Go 源码编译，非计划外添加 | ✅ 保留 golang/host 仅参与编译，不进固件 |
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
| Nikki | `nikki + luci-app-nikki`，官方 `nikkinikki-org/OpenWrt-nikki@main` 作为 feed 拉最新；`mihomo-meta`（`PROVIDES:=mihomo`，默认变体） | `luci-app-nikki` | `luci-i18n-nikki-zh-cn` |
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

- **mosdns / geo 规则库**：官方 `luci-app-mosdns` 的 `LUCI_DEPENDS` 用 `+` 强选 `v2ray-geoip`/`v2ray-geosite`，脚本在克隆后精确删掉这两个 token（并校验结果），`General.config` 同步设 `=n`，否则 `make defconfig` 会重新选中并把旧版 `.dat` 打进固件；去掉后依赖为 `+mosdns +uclient-fetch +geo2txt +ucode`（`geo2txt` 是解包工具，必须保留）。运行时 `mosdns.uc update` 从 Loyalsoldier 的 latest release 下载 `geoip.dat`/`geosite.dat`（带 sha256 校验）到 `/usr/share/v2ray`，`/etc/config/mosdns` 的 `geo_auto_update` 默认 `0` 未改动，用户按需开启或手动执行更新；`mosdns/geo2txt/mihomo/yq` 均为 Go 源码包，需要 `golang/host`，故保留仓库原本的 `laipeng668/packages@master` golang 覆盖（Go 1.27，与 mosdns 官方 `release-build.yml` 使用的 `go1.27` SDK 一致）。feed 自带 Go 1.26 已核验不够用。
- **Nikki**：官方 `nikki/Makefile` 依赖 `+ca-bundle +curl +yq firewall4 +ip-full +kmod-inet-diag +kmod-nft-socket +kmod-nft-tproxy +kmod-tun +kmod-dummy +mihomo`，General.config 已全部提供；`+mihomo` 由 `mihomo-meta`（`PROVIDES:=mihomo`、`DEFAULT_VARIANT:=1`）满足，并显式设 `mihomo-alpha=n` 避免与 `CONFLICTS` 冲突。
- **DNS 链**：`dnsmasq=n + dnsmasq-full=y` 避免双 DNS 服务；mosdns 默认 `enabled=0`、监听 `5335`，不会抢占 53 端口，启用后由 dnsmasq 转发到 5335，与 Nikki 的 nftables 规则不互相覆盖。
- **防火墙**：统一 `firewall4` / nftables；`miniupnpd-nftables` 为默认变体，显式 `miniupnpd-iptables=n`；不引入 iptables 系代理（PassWall / OpenClash 均 `=n`）。
- **NSS**：只裁 `kmod-qca-nss-drv-wifi-meshmgr`（WiFi）；`CONFIG_PACKAGE_sqm-scripts-nss=n` 与 NSS 驱动不冲突。
- **hostupdater / 集客 AC / Lucky**：hostupdater 依赖 `+curl +ca-bundle +luci-base +luci-compat`（已给）；集客 AC 的 `LUCI_EXTRA_DEPENDS:=gecoosac (>=2.2.20251015)` 由同仓库 `gecoosac` 的 `2.2.20251015-5` 满足；`luci-app-lucky` 声明的旧 `luci-lib-*` 依赖由 `luci-compat` 兜底。
- **配置自身**：两个配置文件共 181 个符号（geo 两项改 `=n` 后符号数不变），无重复符号、无同名 `=y` 与 `=n` 冲突；`package_enabled` 的 29 个条件块逐个比对，只有实际启用的插件会触发克隆，PassWall 块不触发（因此不会误删 `v2ray-geodata`）。

---

## 五、引用链接 / 上游仓库核验

- `git ls-remote` 逐项核验下列仓库与分支均存在：
  - 源码 `laipeng668/LibWrt@25.12-nss`；LibWrt `feeds.conf.default` 的全部 7 个 feed：`laipeng668/nss-packages@NSS-LibWrt`、`qosmio/sqm-scripts-nss`（默认 `main`）、`immortalwrt/packages@openwrt-25.12`、`immortalwrt/luci@openwrt-25.12`、`openwrt/routing|telephony|video@openwrt-25.12`
  - 脚本按需克隆：`laipeng668/packages@master`、`immortalwrt/packages@master`、`immortalwrt/luci@master`、`sbwml/luci-app-mosdns@v5`、`nikkinikki-org/OpenWrt-nikki@main`、`GxxkX/hostupdater@main`、`gdy666/luci-app-lucky@main`、`laipeng668/luci-app-gecoosac@main`、`eamonxg/luci-theme-aurora@master`、`eamonxg/luci-app-aurora-config@master`，以及仓库原有的 `jerrykuku/*`、`vernesong/OpenClash`、`laipeng668/luci-app-openlist2`、`NONGFAH/luci-app-athena-led` 等（本配置未启用，但链接仍有效）
- 网页链接：本 fork 仓库/Releases、`laipeng668/LibWrt`、`laipeng668/immortalwrt`、`haiibo/OpenWrt`、`openwrt/keyring` 及各插件 GitHub 仓库均返回 200；`lucky666.cn/docs/build-variants` 与 `release.66666.host/` 已通过页面读取确认内容可用（版本对照表、目录列表、apk 配套包均已核对），沙盒出口对其 curl 返回 403 属访问策略，不影响 GitHub Actions 构建；YouTube 教程与恩山帖子同样为沙盒策略 403，仅作资料链接保留。
- **包管理内置上游**：原 `Build-Packages` / `SDK-script.sh` 引用的 `downloads.openwrt.org` 与 `openwrt/keyring` 已随这两个文件一同删除，本分支不再引用；`keys/openwrt-build-system-1D53D1877742E911.asc` 经 `gpg --show-keys` 读得主指纹 `8A8BC12F46B836C0F9CDB36F1D53D1877742E911`，与原 README 声明一致。
- README 指向旧仓库的 Releases / LibWrt / `openwrt-6.x` 链接已改指本 fork 与现行仓库；`Roc-script.sh` 的固件署名链接改指 `Wu140360/openwrt-ci-roc/releases`。

---

## 六、本分支文件变更

- 新增：`configs/ZN-M2.NoWiFi.config`、`.github/workflows/ZN-M2-NoWiFi-Custom.yml`、`BUILD_REPORT.md`
- 修改：`configs/General.config`、`scripts/Roc-script.sh`、`.github/workflows/Build-OpenWrt.yml`（仅增加 `lucky_version` 输入透传）、`README.md`
- 删除：其它机型/软件包配置与工作流、`scripts/SDK-script.sh`
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 由主题包自带 uci-defaults 设为默认、golang 覆盖、mosdns LUCI_DEPENDS 去掉 geo 数据库强依赖、**Nikki geo 符号链接与 5 条只读校验**、mosdns/Nikki/hostupdater 官方源拉取、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

---

## 七、触发编译

确认本轮 geo 引用改动无误后，在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，分支选 `zn-m2-nowifi-nss-aurora`，`lucky_version` 保持 `auto`。注意 `replacesArtifacts: true` 会整体替换 `ZN-M2-NoWiFi-FullNSS` 的现有资产，需要保留第三版固件请先下载备份。
编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-FullNSS` Tag，含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。

---

## 八、geo 单一数据源：把 mosdns 的 .dat 引用给 Nikki

**结论：Nikki 的 mihomo 不读 `/usr/share/v2ray`，也不叫 `geosite.dat`（是 `GeoSite.dat`），所以这里必须做构建期符号链接；已落地，不改任何 UCI 默认值、不把 .dat 数据打进固件。**

### 8.1 两边差异（全部按官方源码核对）

| 环节 | mosdns（`sbwml/luci-app-mosdns@v5` 的 `mosdns.uc`） | Nikki / mihomo（`OpenWrt-nikki@main` + `MetaCubeX/mihomo@v1.19.35`） |
|---|---|---|
| home / 数据目录 | `v2dat_dir = '/usr/share/v2ray'`，`update_geodat` 里 `mkdir -p` | `nikki.init`: `$PROG -d "$RUN_DIR"`；`include.sh`: `HOME_DIR="/etc/nikki"`、`RUN_DIR="$HOME_DIR/run"` → homeDir = `/etc/nikki/run` |
| 文件名 | `geosite.dat`、`geoip.dat`（小写） | `constant/path.go` 的 `GeoSite()` / `GeoIP()` 在 homeDir 里 `strings.EqualFold` 匹配 `GeoSite.dat` / `GeoIP.dat`；`MMDB()` 匹配 `Country.mmdb` / `geoip.db` / `geoip.metadb` |
| 格式 / 模式 | v2ray protobuf dat | `geodata-mode` 默认 `false`（`utils.go` 的 `geoMode` 初值、`config.go` 的 `DefaultRawConfig`），即 **mmdb 模式**；`mixin.uc` 用 `geoip_format` 生成 `geodata-mode`（`dat` 时为 true） |
| 下载来源 | Loyalsoldier：`v2ray-rules-dat` 的 `geosite.dat`、`geoip` 的 `geoip-only-cn-private.dat`（改名存成 `geoip.dat`） | `config.go` 默认 `geox-url`：MetaCubeX/meta-rules-dat 的 `geosite.dat`、`geoip.dat`、`geoip.metadb`、`GeoLite2-ASN.mmdb` |
| 下载时机 | `/etc/config/mosdns` 的 `geo_auto_update`（默认 `0`），开启后 cron 调 `mosdns.uc update` | `component/geodata/init.go` 的 `InitGeoSite/InitGeoIP/InitASN`：文件不存在或 `Verify` 失败时下载；`geo-auto-update` 默认 `false`（`config.go: GeoAutoUpdate: false`），`mixin.uc` 由 `geox_auto_update` 生成 |
| 数据口径 | `geoip.dat` = only-cn-private 变体（只有 cn / private 类别）；`geosite.dat` 为 v2ray-rules-dat 全量标签（含 `cn`、`private`、`geolocation-!cn`） | mmdb 模式用全量国家 `geoip.metadb`；dat 模式用 `geoip.dat`（全量标签） |

### 8.2 落地做法（构建期只读文件，不改默认设置）

`Roc-script.sh` 的 Nikki 块（且仅在 mosdns 同时启用时）执行：

```
files_root="package/base-files/files"
mkdir -p "$files_root/usr/share/v2ray" "$files_root/etc/nikki/run"
ln -sfn /usr/share/v2ray/geosite.dat "$files_root/etc/nikki/run/GeoSite.dat"
ln -sfn /usr/share/v2ray/geoip.dat  "$files_root/etc/nikki/run/GeoIP.dat"
```

- LibWrt `package/base-files/Makefile` 的 `Package/base-files/install` 用 `$(CP) ./files/* $(1)/` 把这些文件复制进 rootfs，`CP:=cp -fpR` 保留符号链接；`/etc/nikki/run` 同时由 `nikki` 包的 `$(INSTALL_DIR)` 创建，两者合并、不互相覆盖。空目录 `/usr/share/v2ray` 让 mihomo 在 mosdns 尚未下载时也能正常写入（否则 `os.OpenFile` 找不到父目录）。
- **没有任何 UCI 写入、没有 uci-defaults 注入、没有 .dat 数据进固件**；与上一版"geo 不编译进固件"口径完全一致。
- 5 条只读校验：`include.sh` 的 `HOME_DIR="/etc/nikki"` 与 `RUN_DIR="$HOME_DIR/run"`、`nikki.init` 的 `-d "$RUN_DIR"`、`mixin.uc` 的 `'geox-url'`、mosdns.uc 的 `let v2dat_dir = '/usr/share/v2ray'`；任一不符报错终止，防止上游改路径后引用静默失效。已在真实上游源码副本上模拟执行，5 条全通过、链接与空目录正确生成，`bash -n` 通过。

### 8.3 实际效果与限制

1. **GeoSite.dat 立即生效**：mihomo 的 `InitGeoSite` 用 `os.Stat` 跟随软链接，文件存在则 `Verify(L... "CN")` 解析 `GeoSite.dat`（Loyalsoldier 的 v2ray protobuf 格式兼容），不再下载 MetaCubeX 版 `geosite.dat`；Nikki 默认 `nikki.conf` 的 `nameserver_policy` 用 `geosite:private,cn` / `geosite:geolocation-!cn`，这些标签 Loyalsoldier 版都有。
2. **若 mihomo 抢在 mosdns 之前启动**：软链接目标缺失 → `downloadToPath` 会把 MetaCubeX 版数据写进 `/usr/share/v2ray/geosite.dat`（软链接本身不变）；之后 mosdns 更新时 sha256 不同会覆盖成 Loyalsoldier 版，最终收敛到单一数据源，不会破坏链接。`geo-auto-update` 默认 false，mihomo 不会定时反覆盖。
3. **GeoIP.dat 链接按需生效**：mihomo 默认 mmdb 模式不读 `GeoIP.dat`，仍会在运行时下载 `geoip.metadb`（全量国家库）到 `/etc/nikki/run`——**不在固件内、不占 squashfs**。若想连这份也省掉、完全复用 mosdns 的 `geoip.dat`，在 LuCI「Nikki → Mixin → GeoX Config」把 **GeoIP Format 设为 DAT**（即 `nikki.mixin.geoip_format='dat'`），`mixin.uc` 会生成 `geodata-mode: true`；此时 `Verify` 读链接的 GeoIP.dat，`cn`/private 标签可用。**本轮不改这个 UCI 默认值**（保持用户"不改插件默认设置"的口径），需改用 DAT 模式请明确指示或自行在页面设置；注意 mosdns 那份是 only-cn-private 变体，`GEOIP,US` 等非 cn/private 标签在 DAT 模式下不可用。
4. `geox_auto_update` 保持默认关：避免 mihomo 定时更新把软链接目标覆盖成 MetaCubeX 版、与 mosdns 来回覆盖。
5. 每次 sysupgrade 后 `/usr/share/v2ray` 仍由 mosdns 重新下载，`base-files/files` 里的两个软链接随固件带过来，无需重建。
