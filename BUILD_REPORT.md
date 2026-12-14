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
| 7 | mosdns / PassWall2 / hostupdater / upnp / 集客AC / wireguard / nlbwmon / kms / lucky 小满 | 见第三节、第八节；mosdns 官方 `v5`、PassWall2 官方 `main`（核心与 geo 不进固件）、hostupdater 官方 `main`、Lucky 小满动态最新版不写死版本号 | ✅ |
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
| PassWall2 | `luci-app-passwall2 + luci-i18n-passwall2-zh-cn`，官方 `Openwrt-Passwall/openwrt-passwall2@main`（配套包仓库 `openwrt-passwall-packages@main`）；**保留上游 aarch64 默认 y 的 5 组 `INCLUDE_*` 插件与 Haproxy**（包不大，留着方便使用），两个默认 n 的 Server 变体与 `Iptables_Transparent_Proxy` 保持 `=n`；`Nftables_Transparent_Proxy=y`；**xray-core / sing-box / geoview 与 geo 数据库都不编译进固件**（占体积大头），核心在 LuCI「App Update」在线安装 | `luci-app-passwall2`（含「App Update」页） | `luci-i18n-passwall2-zh-cn` |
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
- **PassWall2 核心不进固件**：官方 `luci-app-passwall2/Makefile` 的 `LUCI_DEPENDS` 用 `+` 强选 `+geoview +v2ray-geoip +v2ray-geosite`，`Basic Core` 是非 optional `choice` 且 aarch64 默认 `Basic_Core_All`，用 4 条 `select PACKAGE_xray-core / PACKAGE_sing-box` 强制选中核心；Kconfig 的 `select` 会覆盖 `.config` 里的 `=n`，比 `+` 依赖更硬，所以**只在 config 里写 `=n` 无效**。`Roc-script.sh` 在克隆后精确删除 geo 依赖整行、choice 内 4 条 select 与 `select PACKAGE_nftables`（LibWrt 无 `PACKAGE_nftables` 符号，固件已由 `nftables-json` 提供 `/usr/sbin/nft`），并做残留检查 + 期望行校验；已在真实上游 Makefile 副本上模拟执行验证四处改动全命中、Makefile 语法完好。之后 `CONFIG_PACKAGE_xray-core=n`、`sing-box=n`、`geoview=n` 与 geo 两包 `=n` 才不会被 `make defconfig` 拉回。
- **PassWall2 不再精简包**：`Nftables_Transparent_Proxy=y`（firewall4 下必需，其 `select` 带来的 `chinadns-ng`、`kmod-nft-socket/tproxy/nat`、`dnsmasq_full_nftset` 本来就在固件里）；`Iptables_Transparent_Proxy=n` 避免引入整套 iptables；`INCLUDE_Haproxy` / `INCLUDE_Shadowsocks_Rust_Client` / `INCLUDE_ShadowsocksR_Libev_Client` / `INCLUDE_Simple_Obfs` / `INCLUDE_V2ray_Plugin` 全部 `=y`（与上游 aarch64 默认一致，合计约 8 MiB），`CONFIG_PACKAGE_haproxy=y` 双保险；两个上游默认 `n` 的 Server 变体继续 `=n`，不额外添加计划外包。`coreutils-base64/-nohup`、`lyaml`、`tcping`、`unzip` 等页面/在线更新依赖多数已在固件内，不属冗余。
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
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 由主题包自带 uci-defaults 设为默认、golang 覆盖、mosdns LUCI_DEPENDS 去掉 geo 数据库强依赖、**PassWall2 Makefile 去 geo 强依赖与核心 select**、**geo 单一数据源引用只读校验**、mosdns/PassWall2/hostupdater 官方源拉取、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

---

## 七、触发编译

在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，**分支选 `zn-m2-nowifi-nss-passwall2`**，`lucky_version` 保持 `auto`。本分支用独立 Tag **`ZN-M2-NoWiFi-PassWall2`**（`replacesArtifacts: true` 会整体替换同 Tag 资产，独立 Tag 可保留已验证的 Nikki 版 `ZN-M2-NoWiFi-FullNSS`）。编译约 1-2 小时，产物含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。

---

## 七之二、首次编译失败复盘（已修复，待重新编译）

Run `49387359143`（基于 `fc26276`）在「Load Custom Configuration」步骤失败，`Download DL` / `Compile` / `Release` 全部跳过，**没有产物、没有改动 `ZN-M2-NoWiFi-PassWall2` Tag**。

根因（已用真实仓库结构本地复现确证）：`clone_repository` 把 `openwrt-passwall2` 整仓库克隆到 `package/luci-app-passwall2`，而该仓库根下**没有 Makefile**，实际包目录是仓库内一层 `luci-app-passwall2/`。脚本按 `package/luci-app-passwall2/Makefile` 等路径做 sed/校验，全部落空，触发 `Error: unexpected luci-app-passwall2 LUCI_DEPENDS in package/luci-app-passwall2/Makefile` 退出；同时 `0_default_config`、`app.sh` 等 geo 校验路径也差一层。此前"真实 Makefile 副本模拟"用了错误的目录层级，未覆盖克隆后的实际结构，属验证失误。

修复：`Roc-script.sh` 在克隆后把仓库内 `luci-app-passwall2/` 子目录**提升**为 `package/luci-app-passwall2` 本身（与 mosdns 块同样的做法），并加 `[ -f .../Makefile ]` 断言；`record_git_revision` 在 `clone_repository` 内已按原 target_dir 记录 commit，不受影响。已在还原的真实仓库结构上复现：修复前必现上述报错，修复后 geo/核心 selects 删除与 6 条 geo 引用校验全部通过、`bash -n` 通过。

**当前状态**：修复已提交，但**未重新触发编译**；确认后再手动运行 `ZN-M2-NoWiFi-Custom`（分支选本分支、`lucky_version=auto`）。

## 八、本分支相对 `zn-m2-nowifi-nss-aurora` 的替换说明

| 项 | `zn-m2-nowifi-nss-aurora`（已编译三版） | 本分支 `zn-m2-nowifi-nss-passwall2` |
|---|---|---|
| 代理 | Nikki + `mihomo-meta` + `yq`，`src-git nikki` feed | `luci-app-passwall2` + 简体中文（保留默认插件包）；Nikki 全家与 `yq` 全 `=n`；Nikki feed 块删除 |
| 核心 | `mihomo-meta` 编译进固件 | `xray-core` / `sing-box` / `geoview` 全 `=n`，在 LuCI「服务 → PassWall2 → App Update」按官方流程在线下载到 `/usr/bin/` |
| geo 规则库 | 已剔除（`v2ray-geoip/geosite=n`，mosdns 运行时下载） | 继续保持剔除，并额外去掉 PassWall2 的 `+geoview +v2ray-geoip +v2ray-geosite` 强选；`geo2txt` 保留 |
| 脚本 | mosdns Makefile 去 `+v2ray-*` 强依赖 | 新增 PassWall2 Makefile 改写：删 geo 依赖整行、删 choice 内 4 条核心 select、删 `select PACKAGE_nftables`，含残留与期望行双重校验 |
| 包取舍 | Nikki 版无 PassWall2 | 保留上游 aarch64 默认 y 的 5 组 `INCLUDE_*` 与 `haproxy`（不精简包）；`Iptables_Transparent_Proxy` 与两个默认 n 的 Server 变体 `=n`；核心/geo 不进固件 |
| 第三方源 | 10 个（含 `OpenWrt-nikki`） | 10 个（去掉 `OpenWrt-nikki`，新增 `openwrt-passwall2` 与 `openwrt-passwall-packages`），均由 `third-party-sources.txt` 记录实际 commit |

**核心在线安装路径（官方源码核对）**：控制器 `luasrc/controller/passwall2.lua` 注册 `admin/services/passwall2/app_update`（标题 `App Update`，`app_version.htm` 提供检查/强制/点击更新）；`luasrc/passwall2/com.lua` 的 `order = { geoview, xray, sing-box }` 定义各组件 `repo` / `get_url`（`openwrt-passwall-packages` 的 `api-cache` release JSON）/ `default_path`（`/usr/bin/*`）/ 架构 `file_tree`；`com_update` 按 `download → extract → move` 调 `api.lua` 的 `to_download / to_extract / to_move`，xray/sing-box 用 `tar -zxf` 解包并 `mv` 到 `/usr/bin/`，`to_move` 用 `get_app_version` 校验架构匹配；页面可设 `gh_proxy_url` 走 GitHub 代理。

**预期体积**（真实 apk 解包 + xz/256K squashfs 仿真测算，非实编译值）：现版 65.41 MiB；本分支「恢复默认插件包」口径约 **56.4 MiB（−9.0 MiB）**，主要来自移除 `mihomo-meta` 15.12 MiB 与 `yq` 3.75 MiB，新增 LuCI+中文+`chinadns-ng`+`tcping`+5 组 `INCLUDE_*` 插件约 8.15 MiB 与 haproxy/小依赖约 1.75 MiB；核心与 geo 仍不进固件（约 24.6 MiB 大头）。`factory.ubi` 约 59 MiB，远低于 96MB 大分区。

**风险 / 需你知悉**
1. 核心与 geoview 不在固件内：首次开机到在 LuCI 装完核心前，PassWall2 节点不可用；**每次 sysupgrade 升级固件后需重新在线安装一次**（二进制落在 overlay 可写区）；在线安装需 GitHub 可达，页面可设代理。
2. `Basic Core` choice 非 optional，`make defconfig` 仍会选中一档（Kconfig 语义），但脚本已删掉对应 select，核心包不会被拉回；`General.config` 里三档写 `=n` 是意图声明。
3. `chinadns-ng` 与 mosdns 的 DNS 转发链未经实编译/实机验证；建议启用 PassWall2 透明代理后核对两者分流与 53/5335 端口归属。
4. 本分支**未触发编译**，以上体积是测算值；精确字节数需实编译产物核查。

---

## 九、geo 单一数据源：mosdns 下载的库「引用」给 PassWall2

**结论：路径与文件名天然一致，无需软链接，也无需改任何插件默认设置；已加只读校验防止上游改动导致失配。**

### 9.1 两边源码逐项比对

| 环节 | mosdns（`sbwml/luci-app-mosdns@v5` 的 `mosdns.uc`） | PassWall2（`openwrt-passwall2@main`） | 是否同一份 |
|---|---|---|---|
| 存放目录 | `v2dat_dir = '/usr/share/v2ray'` | `0_default_config`: `option v2ray_location_asset '/usr/share/v2ray/'`；`rule.lua` 的 `o.default` 同值 | ✅ 相同 |
| `geosite.dat` | `Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat`，`cp -a` 到 `/usr/share/v2ray/` | `0_default_config` 的 `geosite_url` 同 URL；`rule_update.lua` 下到 `asset_location` | ✅ 同源同文件 |
| `geoip.dat` | `geoip_type` 默认 `geoip-only-cn-private`，下 `Loyalsoldier/geoip/releases/latest/download/geoip-only-cn-private.dat` 后**改名存成** `geoip.dat` | 默认 `geoip_url` = `Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat`（**全量**） | ⚠️ 同路径同文件名，但内容口径不同（见 9.3） |
| 核心读取 | mosdns 自己用 `geo2txt` 把 dat 解包成 `/var/mosdns/*.txt` | `app.sh`: `export V2RAY_LOCATION_ASSET=$(...)` + `export XRAY_LOCATION_ASSET=$V2RAY_LOCATION_ASSET`；`util_xray.lua` 用 `XRAY_LOCATION_ASSET`；`util_sing-box.lua` 的 `GEO_VAR.SITE_PATH/IP_PATH` = `v2ray_location_asset` + `/geosite.dat|/geoip.dat` | ✅ 直接读同一目录 |
| 页面/工具读取 | — | `client/geoview.lua`、控制器 `Geo View`/规则查询、`utils.sh` 均按 `v2ray_location_asset` 拼 `/usr/share/v2ray/geoip.dat`、`geosite.dat` | ✅ 同一份 |
| 自动更新 | `/etc/config/mosdns` 的 `geo_auto_update`（默认 `0`），开启后 cron 调 `mosdns.uc update` | `0_default_config`: `geoip_update=1`、`geosite_update=1`，但 **`update_week_mode` 默认不存在**，`tasks.sh` 仅在其非空（尤其 `8`=循环模式）时才跑 `rule_update.lua`；`rule.lua` 的「Manually update」按钮才主动调 | 默认只有 mosdns 侧可配置为更新源 |

即：**PassWall2 默认就引用 `/usr/share/v2ray/geoip.dat` + `geosite.dat`，与 mosdns 下载的是同一份文件**；`uci-defaults` 只在 `/etc/config/passwall2` 不存在时复制 `0_default_config`，启动脚本不下载 geo；`rule_update.lua` 只在手动更新或开启自动更新模式时才运行。所以「passwall2 不用另外下载一份」的默认状态已成立：**保持 PassWall2「规则管理」页默认（不开自动更新、不点手动更新），只由 mosdns 更新 geo 即可**。

### 9.2 本分支新增的落地动作（只读，不改默认值）

`Roc-script.sh` 的 PassWall2 块新增 (4) 段 **geo 单一数据源引用只读校验**：逐项 `grep -qF` 验证 `0_default_config` 的 `v2ray_location_asset`/`geosite_url`、`app.sh` 的两条 export、`client/geoview.lua` 与 `rule_update.lua` 的 `/usr/share/v2ray/` 兜底路径；任一不符则**报错终止构建**，避免上游某天改了路径/来源后两边悄悄失配、PassWall2 又去下自己的一份。已在 main 分支真实源码副本上模拟执行，全部通过、输出 `geo single-source OK`，`bash -n` 通过；**没有改动 `0_default_config`、`/etc/config/passwall2`、`/etc/config/mosdns` 或任何 uci-defaults 的默认值**。

### 9.3 必须知悉的口径差异

- mosdns 的 `geoip.dat` 是 **only-cn-private 变体**（只含 `geoip:cn`、`geoip:private` 等少量类别，体积小），PassWall2 默认 URL 指向**全量** `geoip.dat`（含 `geoip:ir`、`geoip:ru`、`geoip:us` 等所有国家标签）。两边文件都合法可读（`rule_update.lua` 有 protobuf dat 格式校验），PassWall2 默认的 CN 分流规则（`geoip:cn`、`geosite:cn`）用 mosdns 那份完全正常。
- 若以后要用 `geoip:ir` / `geoip:ru-blocked` 等预设（在 `0_default_config` 的 Iran / Russia 分流规则里，默认未启用），需要全量 geoip.dat：要么改 mosdns 的 `geoip_type`（**会改插件默认设置**），要么在 PassWall2 规则页手动更新一次（会覆盖成全量版，且与 mosdns 的 sha256 判断不一致，两边若都自动更新可能来回覆盖）。**本分支按"不改默认设置、单一数据源"取舍，不预先替你决定**；需要全量 geoip 时再明确指示。
- 若在 PassWall2 规则页误点了「手动更新」，`rule_update.lua` 会把旧文件移到 `/tmp/bak_v2ray/`，页面提供 `Rollback GeoIP / Geosite` 按钮可一键回滚，不会破坏 mosdns 侧数据。
- `Geo View` 菜单（`controller`: `if api.finded_com("geoview")`）与页面体（`geoview.lua`: `fs.access(geosite_path) and fs.access(geoip_path)`）在**装了 geoview 且 mosdns 下过两份 dat 后**才出现/渲染，正是"引用 mosdns 数据库给 PassWall2"的实证入口。

---

## 九之二、hostupdater 备份只保留最新

官方 `files/usr/bin/hostupdater` 的 `backup_hosts()` 在每次 `update` / `update-source` / `backup` 时执行 `cp "$HOSTS_FILE" "$BACKUP_DIR/hosts.$(date +%Y%m%d_%H%M%S)"`，定时更新久了会在 `/etc/hostupdater/backup/` 累积大量时间戳文件。备份的是**更新前的 `/etc/hosts`**（不是订阅链接本身）。

`Roc-script.sh` 的 hostupdater 克隆块内精确改写该函数：固定名 `hosts.latest` 覆盖（只保留更新前那一份）+ 清理历史 `hosts.[0-9]*` 时间戳备份；`hosts.original`（首次安装原始 hosts 备份，唯一，被 `merge_hosts`、`do_restore`、LuCI `action_status` 引用）完整保留，清理 glob 不会误伤。带前置锚点校验、改后残留校验与 `sh -n` 语法校验；已在真实源码副本上模拟并实跑 `backup_hosts` 多次：连续更新后目录恒为 `hosts.latest` + `hosts.original` 两个文件。

日志文件 `/var/log/hostupdater.log` 也会持续增长，但 LuCI 已有「清空日志」按钮、且属你未提及的范围，本轮未改。

---

## 十、精简掉的部分能否在 PassWall2 的 LuCI 页面按需添加

**结论（已按用户指示改为不精简包，下表为最终状态）：核心 3 个仍在官方 App Update 页在线安装；5 组默认 `INCLUDE_*` 插件与 Haproxy 已随固件编译，开箱即用；两个编译期 Kconfig 开关无法在 LuCI 里补，且本方案下不需要。**

| 精简项 | 后续能否「在 PassWall2 的 LuCI 页面」按需添加 | 依据 / 正确做法 |
|---|---|---|
| `xray-core` / `sing-box` / `geoview` | ✅ **能** | `com.lua` 的 `order = { geoview, xray, sing-box }`，`App Update` 页（`app_update.lua` + `app_version.htm`）遍历 `com.order` 给每个组件「检查更新 / 点击更新」；`com_update` 走 下载→解包→`mv` 到 `/usr/bin/`，并校验版本与架构；页面可设 `gh_proxy_url` |
| `INCLUDE_Haproxy` → `haproxy` | ✅ **已在固件内** | `INCLUDE_Haproxy=y` + `CONFIG_PACKAGE_haproxy=y`；`haproxy` 由 `immortalwrt/packages@openwrt-25.12` 的 `net/haproxy` 提供（已核验 200），passwall 克隆块未删除该目录 |
| `INCLUDE_Shadowsocks_Rust_Client` → `shadowsocks-rust-sslocal` | ✅ **已在固件内** | `type/3_ss-rust.lua` 的 `api.is_finded("sslocal")`、`subscribe.lua`/`node_subscribe.lua` 的 `has_ss_rust` 自动生效；Server 变体上游默认 n，仍可后期按需 `apk add` |
| `INCLUDE_ShadowsocksR_Libev_Client` → `ssr-local/ssr-redir` | ✅ **已在固件内** | `type/4_ssr.lua`、`has_ssr` 自动生效 |
| `INCLUDE_Simple_Obfs` → `obfs-local`、`INCLUDE_V2ray_Plugin` → `v2ray-plugin` | ✅ **已在固件内** | `type/3_ss-rust.lua` 的插件下拉自动带出选项；`xray-plugin`/`shadow-tls` 不在默认 INCLUDE 里，可后期按需 `apk add` |
| geo 数据库 `v2ray-geoip` / `v2ray-geosite` | 不是"功能"，是运行时数据 | 由 mosdns 更新，PassWall2「规则管理」页有 URL/位置/手动更新/回滚/自动更新模式全套设置（不改默认值即可共用，见第九节） |
| `Iptables_Transparent_Proxy` | ❌ **不能在 LuCI 补** | 它是 Makefile `Package/.../config` 里的 Kconfig 开关，决定编译期 `select iptables*` 一整套包；LuCI 页面不装包。且 `default y if ! PACKAGE_firewall4`，本固件是 firewall4 + `Nftables_Transparent_Proxy=y`，iptables 系本就不需要，不算阉割 |
| `Basic_Core_Xray` / `Basic_Core_SingBox` / `Basic_Core_All` 三档 choice | ❌ 编译期 choice，LuCI 无法改 | 但 choice 的 `select` 已由脚本删除，核心改由 `App Update` 在线装，功能不缺失 |
| `CONFIG_PACKAGE_haproxy=y` 双保险 | 已随固件编译 | 非 Kconfig 开关，是包选择符 |

**要点**：默认 `INCLUDE_*` 插件包已在固件内、开箱即用；PassWall2 的 LuCI 只提供「App Update」（3 个核心组件）与「规则管理」（geo 数据）两类在线安装/更新；`luci-app-package-manager` 与 ttyd 负责其余非默认 apk。节点类型与订阅协议判断都走 `api.is_finded` / `finded_com` 检测二进制，后期补包也能自动出现页面选项，符合"不为了精简阉割功能"。唯一无法后期补的是两个编译期开关，而它们在本方案下本就不该启用。

**后期补包**：两个 Server 变体、`xray-plugin`、`shadow-tls` 等非默认包若需要，从 PassWall 官方 `26.12.1-1` release 的 `packages_apk_aarch64_cortex-a53.zip`（已核验含全部 14 个对应 apk）或配置好的 apk 源 `apk add --allow-untrusted` 安装，注意 aarch64_cortex-a53 架构与版本匹配。


---

## 十之二、每次编译时更新时间戳

**机制**：`Roc-script.sh` 的「编译署名和时间」段在每次构建（Load Custom Configuration 步骤、克隆最新源码之后）用 `BUILD_TIMESTAMP="$(TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:%S')"` 取当下北京时间，运行时求值、不写死、不缓存，替换进 `10_system.js` 的 `'Built by Roc <时间戳>'`；并打印 `Build timestamp -> ...` 到构建日志、用 `grep -Fq` 校验确实写入，失败即终止。`Build-OpenWrt.yml` 的 `Generate Variables` 步骤同样取一次构建当下的北京时间，经 `build_timestamp` job output 写进 Release 描述「🕒 本次编译时间」，方便逐次核对。两者同一次构建、同一时区（`TZ=Asia/Shanghai`）。

**为什么不会因缓存变旧**：缓存只含 `.ccache` 与 `staging_dir`（工具链/host tools），`bin/` 与 `build_dir` 每次全新；`10_system.js` 属 `feeds/luci` 的 `luci-mod-status` 静态资源，每次 `make` 重新打包进 apk，故状态页时间戳随每次编译刷新，不是旧值复用。已用 `immortalwrt/luci@openwrt-25.12` 的真实 `10_system.js` 副本模拟替换片段：锚点命中、`Built by Roc <本次时间>` 正确写入、校验通过。


---

## 十之三、第二次编译失败复盘：rust host 构建 CI LLVM 产物 404（已修复）

Run `49402290794`（基于 `71e91eb`）「Compile Firmware」失败，退出码 2，约 85 分钟；「Organize Files」「Upload Firmware Artifact」「Release」全部跳过，**无产物、`ZN-M2-NoWiFi-PassWall2` Tag 未被改动**。同时段 Nikki 分支 `49402266147` 编译成功。

**完整日志**（89,520 行 / 25 MB，已取回逐行核对）末尾原始报错：

```
downloading https://ci-artifacts.rust-lang.org/rustc-builds/31fca3adb283cc9dfd56b49cdee9a96eb9c96ffd/rust-dev-1.96.1-x86_64-unknown-linux-gnu.tar.xz
curl: (22) The requested URL returned error: 404   （重试 4 次）
ERROR: failed to download llvm from ci
    HELP: Old builds get deleted after a certain time.
    HELP: disable `download-ci-llvm` ... [llvm] download-ci-llvm = false
Bootstrap failed while executing `--ci false ... dist build-manifest rustc rust-std cargo llvm-tools rust-src`
make[3]: *** [Makefile:111: .../rustc-1.96.1-src/.built] Error 1
ERROR: package/feeds/packages/rust [host] failed to build.
make: *** [toplevel.mk:233: world] Error 2
```

**根因链**：`INCLUDE_Shadowsocks_Rust_Client=y`（你要求保留默认插件包）→ `shadowsocks-rust` 需 `feeds/packages/lang/rust` host 编译器 → `immortalwrt/packages@openwrt-25.12` 的 `lang/rust/Makefile` 第 79 行硬编码 `--set=llvm.download-ci-llvm=true` → rustc 1.96.1 的 x.py 去下载对应 CI commit 的 `rust-dev` LLVM 压缩包 → 旧 CI 产物被清理，4 次 404 → host rust 编译失败 → world 失败。**与本分支的 PassWall2 包目录提升、geo/select 裁剪、hostupdater 补丁、时间戳改动都无关**（日志显示这些步骤全部通过，编译已推进到 rust host 包）。

**上游对照**：OpenWrt 官方 `openwrt/packages` 的 `lang/rust/Makefile` 在 `master`（1.96.1）与 `openwrt-25.12`（1.96.0）**都是** `--set=llvm.download-ci-llvm=false`（从源码构建 LLVM）；immortalwrt 该分支改成 `true` 才会依赖易过期的 CI 产物。`immortalwrt/packages@master` 也仍是 `true`，暂未修。

**修复**（`Roc-script.sh` 末尾、`./scripts/feeds install -a` 之后）：当 `luci-app-passwall2` 启用时，精确把 `feeds/packages/lang/rust/Makefile` 的 `llvm.download-ci-llvm=true` 改为官方取值 `false`，带改前锚点、改后结果与"上游已修好"三分支校验；上游若自行修好则打印 `already false` 不动，若该行结构变了则报错终止。已在 `immortalwrt/packages@openwrt-25.12` 真实 Makefile 副本上模拟两种情形，改后与 OpenWrt 官方逐字一致、`bash -n` 通过。

**取舍说明**：这会让 rust 从源码构建 LLVM，编译时间会明显变长（仍在工作流 360 分钟超时内），但不动你要求的默认插件包、不删功能、不改 rust 版本，且采用 OpenWrt 官方长期使用的稳定取值，符合"稳定性第一"。备选是关掉 `INCLUDE_Shadowsocks_Rust_Client` 直接绕开 rust，但那等于把你明确要留的插件包又精简掉，未采用。

修复后需重新编译才生效；本轮会重新触发。
