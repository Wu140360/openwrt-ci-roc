# 兆能 M2 无 WiFi 满血 NSS 固件 · 需求核查报告

- **操作分支**：`zn-m2-nowifi-nss-aurora`（新建，基于 `Wu140360/openwrt-ci-roc` master `b02bc67`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss`（已拉取并阅读 `feeds.conf.default`、`target/linux/qualcommax/*`、`scripts/feeds` 等）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`，仅 `workflow_dispatch`，**push 不会触发编译**
- **Release Tag / 产物前缀**：`ZN-M2-NoWiFi-FullNSS`
- **当前状态**：本分支此前已编译并核查三版产物（现 Release `ZN-M2-NoWiFi-FullNSS`）；本轮按追加需求完成「Nikki 默认 DAT 格式 + geo 读取目录改到 /usr/share/v2ray」改动，**本轮未触发编译**，改后需重新编译才生效。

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
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 由主题包自带 uci-defaults 设为默认、golang 覆盖、mosdns LUCI_DEPENDS 去掉 geo 数据库强依赖、**Nikki 默认 DAT（nikki.conf 插入 geoip_format=dat）+ 目录级 geo 引用与 7 条上游只读校验**、mosdns/Nikki/hostupdater 官方源拉取、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

---

## 七、触发编译

确认本轮 geo 引用改动无误后，在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，分支选 `zn-m2-nowifi-nss-aurora`，`lucky_version` 保持 `auto`。注意 `replacesArtifacts: true` 会整体替换 `ZN-M2-NoWiFi-FullNSS` 的现有资产，需要保留第三版固件请先下载备份。
编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-FullNSS` Tag，含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。

---

## 八、geo 单一数据源：Nikki 默认 DAT + 读取目录改到 mosdns 的 geo 目录

**结论：Nikki 已改为默认 DAT 格式（`geodata-mode=true`），并把 geo 库读取落到 mosdns 下载目录 `/usr/share/v2ray`；两边是同一份 `.dat` 文件、同一种 v2ray protobuf 格式、同一个更新源。**

### 8.1 两边差异与为什么必须做引用（官方源码核对）

| 环节 | mosdns（`sbwml/luci-app-mosdns@v5` 的 `mosdns.uc`） | Nikki / mihomo（`@main` + `MetaCubeX/mihomo@v1.19.35`） |
|---|---|---|
| 目录 | `v2dat_dir = '/usr/share/v2ray'`，`update_geodat` 里 `mkdir -p` | `nikki.init`: `$PROG -d "$RUN_DIR"`；`include.sh`: `HOME_DIR="/etc/nikki"`、`RUN_DIR="$HOME_DIR/run"` → homeDir = `/etc/nikki/run` |
| 文件名 | `geosite.dat`、`geoip.dat`（小写） | `constant/path.go` 的 `GeoSite()`/`GeoIP()` 在 homeDir 里 `strings.EqualFold` 匹配 **`GeoSite.dat`/`GeoIP.dat`**，并把 `GeositeName`/`GeoipName` 设为实际文件名 |
| 模式 | v2ray protobuf dat | `geodata-mode` 默认 `false`（`utils.go` 的 `geoMode` 初值、`config.go` 的 `DefaultRawConfig`）→ **mmdb 模式**；`mixin.uc` 由 `nikki.mixin.geoip_format` 生成 `config['geodata-mode']`（`'dat'` → true） |
| 默认下载源 | Loyalsoldier：`v2ray-rules-dat` 的 `geosite.dat`、`geoip` 的 `geoip-only-cn-private.dat`（改名存成 `geoip.dat`） | `config.go` 默认 `geox-url`：MetaCubeX/meta-rules-dat 的 `geosite.dat`/`geoip.dat`/`geoip.metadb` |
| 下载时机 | `geo_auto_update`（默认 `0`），开启后 cron 调 `mosdns.uc update` | `component/geodata/init.go` 的 `InitGeoSite/InitGeoIP`：文件不存在或 `Verify` 失败才下载；`geo-auto-update` 默认 false |

**生效链已闭环**：`nikki.conf` 的 `geoip_format=dat` → `mixin.uc` 生成 `geodata-mode: true`（`trim_all` 保留 boolean true）→ yq 合并进 `config.yaml` → `parseGeneral` → `hub/executor.updateGeneral` 的 `geodata.SetGeodataMode(general.GeodataMode)` → `InitGeoIP` 走 `GeodataMode()` 分支 → `C.Path.GeoIP()` 命中链接 → `Verify` → `LoadGeoIPMatcher("CN")` → memconservative loader 解析。

### 8.2 本轮落地（不改 Nikki 运行结构，不带 .dat 数据进固件）

**(1) 默认 DAT**：`Roc-script.sh` 在克隆后的 `feeds/nikki/nikki/files/nikki.conf` 的 `config mixin 'mixin'` 段精确插入一行 `option 'geoip_format' 'dat'`，用重定向写回避免 `sed -i` 权限噪音；插入前校验上游尚未定义 `geoip_format`，插入后校验恰好 1 处。选"改包内默认配置文件"而非 uci-defaults 注入：与官方配置同源、不产生运行时覆盖脚本；`/etc/config/nikki` 在 `Package/nikki/conffiles` 里，用户后续可在 LuCI「Mixin → GeoX Config」改回 mmdb，sysupgrade 保留配置不会覆盖用户值。

**(2) 读取目录改到 `/usr/share/v2ray`**：mihomo 的 geodata 路径写死在 `-d` 指定的 homeDir，Config 里**没有独立 geodata 目录项**；硬改 `-d` 会连带把 `config.yaml`、`providers/` 一起搬走，并与 `nikki` 包 Makefile 的 4 条 `$(INSTALL_DIR) .../etc/nikki/run*` 冲突（apk 目录/软链接归属冲突、订阅缓存目录缺失）。所以不动 Nikki 结构，改为在 `package/base-files/files` 下建**目录级引用**：

```
/usr/share/v2ray/                                  空目录（mosdns 运行时下载 .dat 到这里）
/usr/share/v2ray/GeoSite.dat -> geosite.dat        目录内相对别名
/usr/share/v2ray/GeoIP.dat  -> geoip.dat           目录内相对别名
/etc/nikki/run/GeoSite.dat -> /usr/share/v2ray/GeoSite.dat
/etc/nikki/run/GeoIP.dat  -> /usr/share/v2ray/GeoIP.dat
```

前两个别名把 `/usr/share/v2ray` 变成 mihomo 可直接读的 geo 库目录（因 `EqualFold`，其实直接以该目录为 home 也能命中小写文件）；后两个把 Nikki 的读取落进该目录。LibWrt `package/base-files/Makefile` 的 `$(CP) ./files/* $(1)/`（`CP:=cp -fpR`，保留 symlink）复制进 rootfs；`/etc/nikki/run` 真实目录仍由 `nikki` 包 `$(INSTALL_DIR)` 创建，两者合并无冲突。**没有 UCI 写入、没有 uci-defaults 注入、没有任何 .dat 数据进固件**，与"geo 不编译进固件"口径一致。

**(3) 防失配校验**：7 条上游只读校验（`HOME_DIR`、`RUN_DIR`、`-d "$RUN_DIR"`、`config['geodata-mode']` 生成式、`'geox-url'`、mosdns 的 `v2dat_dir`、`config mixin 'mixin'` 段）+ 插入后 3 重自检；任一不符报错终止。已在 main/v5/v1.19.35 真实源码副本上模拟执行：全部通过，`nikki.conf` 第 27 行正确插入、4 个链接与两个空目录正确生成、stderr 无噪音、`bash -n` 通过。

### 8.3 两处行为变化

- DAT 模式下 mihomo 不再需要 `geoip.metadb`，**运行时那份额外下载也省掉了**（上一版 mmdb 模式仍会下 `geoip.metadb` 到 overlay，虽不占 squashfs）。`InitGeoIP` 现在读链接的 `GeoIP.dat` = mosdns 的 `geoip.dat`。
- 若 mihomo 抢在 mosdns 前启动：链接目标缺失 → `downloadToPath` 会把 MetaCubeX 版数据写进 `/usr/share/v2ray/geosite.dat`（链接本身不变），之后 mosdns 按 sha256 覆盖成 Loyalsoldier 版，最终收敛到单一数据源；`geo-auto-update` 默认 false，不会来回覆盖。

---

## 九、mosdns 与 Nikki 的 geo 库是否一致（逐项结论）

| 维度 | 结论 | 依据 |
|---|---|---|
| 是否同一份文件 | ✅ **是** | 只有 `/usr/share/v2ray/geosite.dat` 与 `geoip.dat` 两份，由 mosdns `update_geodat` 下载；Nikki 通过链接读它们，`InitGeoSite/InitGeoIP` 在文件存在且 `Verify` 通过时不下载 |
| 数据格式 | ✅ **一致** | 都是 v2ray protobuf dat。Loyalsoldier/geoip 的 CLI 输出格式就叫 `v2rayGeoIPDat`，v2ray-rules-dat 的 geosite 用同一 `router.GeoSiteList` schema；mihomo `component/geodata/memconservative/decode.go` 用 `protowire` 按 field 10（field 1 / wire 2）解析，与 MetaCubeX 自己的 dat 同格式；`memconservative` 是 mihomo 默认 loader |
| 更新源 | ✅ **只有一处** | mosdns 的 `geo_auto_update` / `mosdns.uc update`；mihomo `geo-auto-update` 默认 false，`geox_auto_update` 未设。不会各下一份 |
| `geosite.dat` 内容 | ✅ 同源且够用 | 两边都是 Loyalsoldier/v2ray-rules-dat latest 的 `geosite.dat`，标签体系一致；Nikki 默认 `nikki.conf` 的 `nameserver_policy` 用 `geosite:private,cn` / `geosite:geolocation-!cn`，Loyalsoldier 版都有 |
| `geoip.dat` 内容 | ⚠️ **同一份，但是精简版** | mosdns 默认 `geoip_type=geoip-only-cn-private`，下的是 `geoip-only-cn-private.dat` 改名存成 `geoip.dat`。Loyalsoldier README 明确该变体**只含 `geoip:cn`、`geoip:cn-without-bgp`、`geoip:private`** 三个类别；而 Nikki 原生默认（MetaCubeX 全量 `geoip.dat`）含所有国家标签 |

**一句话**：一致——同一份文件、同一格式、同一更新源；但相对 Nikki 原生默认的数据源，`geoip.dat` 是"精简版国家库"，`GEOIP,US` / `GEOIP,JP` / `GEOIP,IR` 等非 cn/private 类别在 DAT 模式下无命中。**默认配置不受影响**：`nikki.conf` 里没有任何 `geoip:` 规则（nameserver_policy 全用 geosite），`bypass_china_mainland_ip` 走静态 `/etc/nikki/nftables/geoip_cn.nft`，不读 dat。

**若以后要全量国家库**：把 mosdns 的 `geoip_type` 从 `geoip-only-cn-private` 改成 `geoip`（Loyalsoldier 全量 `geoip.dat`），两边同时受益、仍是同一份文件；但那会改 mosdns 的默认设置，需明确指示。当前按"不改默认设置 + 单一数据源"的取舍保持精简版。

**版本状态**：本轮只改配置与脚本，**未触发编译**；`zn-m2-nowifi-nss-aurora` 现有 Release `ZN-M2-NoWiFi-FullNSS`（第三版）不含 DAT 默认值与目录级引用，需重新编译才生效。触发时 `replacesArtifacts: true` 会整体替换该 Tag 资产，想保留第三版请先下载备份。
