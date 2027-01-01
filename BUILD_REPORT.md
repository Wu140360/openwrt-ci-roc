# 兆能 M2 无 WiFi 满血 NSS 固件 · 需求核查报告

- **操作分支**：`zn-m2-nowifi-nss-aurora`（新建，基于 `Wu140360/openwrt-ci-roc` master `b02bc67`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss`（已拉取并阅读 `feeds.conf.default`、`target/linux/qualcommax/*`、`scripts/feeds` 等）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`，仅 `workflow_dispatch`，**push 不会触发编译**
- **Release Tag / 产物前缀**：`ZN-M2-NoWiFi-FullNSS`
- **当前状态**：已回滚到 `b491e1e` 并删除 hostupdater；随后按 12 条要求独立复核、补齐合规缺口，并让 Nikki 复用 mosdns 的 geosite.dat，**未触发任何编译**。
- **维护记录**：回滚丢弃 `e1575ff` 之后的 8 个提交。本轮**未采用**被丢弃提交的代码，而是重新拉取上游源码（`sbwml/luci-app-mosdns@v5`、`nikkinikki-org/OpenWrt-nikki@main`、`eamonxg/luci-theme-aurora@master`、`immortalwrt/luci|packages@openwrt-25.12`、`laipeng668/LibWrt@25.12-nss`）逐项核查后按需求重新实现，见第六、八节。

---

## 一、12 条要求逐条核查

| # | 要求 | 落实方式 | 结论 |
|---|---|---|---|
| 1 | 完全不要 WiFi；q6_region 缩到 16M | `ZN-M2.NoWiFi.config` 把 `kmod-ath11k*`、`ath11k-firmware-*`、`ipq-wifi-zn_m2`、`wpad-*`、`hostapd-common`、`kmod-ath/mac80211/cfg80211`、`iw`、`wireless-regdb`、`wifi-scripts`、`kmod-qca-nss-drv-wifi-meshmgr` 全设 `=n`，并按仓库 `JDCloud.NoWiFi.config` 写法用 `-包名` 剔除机型包；`Roc-script.sh` 另从 `target/linux/qualcommax/Makefile` 的 `DEFAULT_PACKAGES` 裁掉 `wpad-openssl/kmod-ath11k*/wifi-meshmgr`、清空 `Device/zn_m2` 的 `DEVICE_PACKAGES`、把 `ipq6000-m2.dts` 的 `&wifi` 改为 `status="disabled"`；`ipq6018-512m.dtsi` 的 `q6_region` 由 `0x3700000`(55MB) 改为 `0x01000000`(16MB) | ✅ 已在真实上游文件副本上模拟执行脚本片段验证：四处改动均命中，无残留 WiFi 默认包 |
| 2 | 满血 NSS，排除 WiFi 部分 | `DEFAULT_PACKAGES` 中 17 个 `kmod-qca-nss-drv-*` 连同 `kmod-qca-nss-ecm`、`kmod-qca-nss-dp`、`kmod-nss-ifb` 全部保留，仅剔除 `wifi-meshmgr`；`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`（沿用本仓库 `IPQ60XX.config` 写法，非 WiFi 特性全部可用） | ✅ |
| 3 | USB3.0 挂 U 盘 | LibWrt `ipq6018-common.dtsi` 已把 `&usb2/&usb3/&ssphy_0/&qusb_phy_0/1` 设为 `okay`；配置补 `kmod-usb3`、`kmod-usb-dwc3(-qcom)`、`kmod-usb-storage(-extras/-uas)`、`block-mount`、`kmod-fs-vfat/exfat/ntfs3/ext4/f2fs`、`kmod-nls-cp437/iso8859-1/utf8/cp936`、`dosfstools`、`exfat-mkfs`、`exfat-fsck`、`usbutils/lsblk/blkid/fdisk/e2fsprogs/fstrim/hdparm` | ✅ 挂载页由 `block-mount + luci-mod-system` 提供，未装 diskman（与小满存储管理重复） |
| 4 | ttyd 终端 + 配置/调试工具 | `ttyd + luci-app-ttyd + luci-i18n-ttyd-zh-cn`；工具 `tmux/btop/nano-full/curl/ca-bundle/tcpdump/iperf3/ethtool/ip-full/coremark/usbutils/lsblk/blkid/fdisk/cfdisk/sgdisk/e2fsprogs/tune2fs/fstrim/hdparm/dmesg/mtr-nojson/nssinfo`（按要求用 btop 替换 htop；`btop` 来自 `immortalwrt/packages@openwrt-25.12` 的 `admin/btop` 1.4.7，依赖 `+libstdcpp` 由构建系统自动带入） | ✅ 各包已逐一在上游 feed / LibWrt `package/utils` 中核对定义存在 |
| 5 | Aurora 主题、全部插件有 LuCI 页、全简体中文 | `luci-theme-aurora + luci-app-aurora-config + luci-i18n-aurora-config-zh-cn`，并写 `files/etc/uci-defaults/99-znm2-aurora` 锁定默认主题；`CONFIG_LUCI_LANG_zh_Hans=y`、`zh_Hant` 关闭，`luci-i18n-base-zh-cn` 及各插件 zh-cn 语言包逐一显式开启 | ✅ 见第三节 |
| 6 | 齐全基本网络功能 | `ppp/ppp-mod-pppoe/luci-proto-ppp/luci-proto-ipv6/odhcp6c/odhcpd-ipv6only/firewall4/dnsmasq-full/ip-full/kmod-nft-tproxy/kmod-nft-socket/kmod-tun/kmod-inet-diag/kmod-dummy/yq/uclient-fetch/ucode` + NSS 默认包带来的 PPPoE/GRE/L2TPv2/PPTP/VXLAN/VLAN/Bridge/MAP-T/TUN6RD/TUNIPIP6/MATCH/MIRROR/IGS/Qdisc | ✅ |
| 7 | mosdns / Nikki / upnp / 集客AC / wireguard / nlbwmon / kms / lucky 小满（hostupdater 按后续维护指令删除），且 IP 地址库不进固件 | 见第三、八节；`v2ray-geoip/geosite` 改 `=n` 并断开 `luci-app-mosdns` 的 `LUCI_DEPENDS` 强依赖，改由官方 `mosdns.uc update` 运行时下载最新版（sha256 校验）+ `geo2txt` 解包；Nikki 复用 mosdns 的 `geosite.dat`，不再下载自己的一份 | ✅ |
| 8 | 常用配置维护测试 | `luci-app-firewall`、`luci-app-package-manager`、`luci-app-cpufreq`（target 默认包）及第 4 条工具集；`iperf3/tcpdump/mtr/ethtool/coremark` 覆盖测速、抓包、路由与 CPU 基准 | ✅ |
| 9 | 性能/稳定/降体积/不冗余/不阉割 | `CONFIG_CCACHE=y`、`zram-swap + LZ4`、`autocore`；`dnsmasq=n + dnsmasq-full=y` 去重；不编译 WiFi、不编译 PassWall/OpenClash/Aria2/nginx/DDNS/ACME/WoL/FRP/Samba/OpenList2 等计划外或与小满重复的包；保留 `laipeng668/packages@master` 的 Go 1.27 覆盖是因 mosdns/Nikki/yq 需 Go 源码编译。Aurora 默认主题改由主题包自带 `30_luci-theme-aurora` 负责，删除重复的自注入 `99-znm2-aurora`；不带 geo 数据但保留官方运行时更新与首次补齐，不阉割 geo 规则；`geosite.dat` 单份共享（Nikki 侧省 4.20 MB 运行时空间），`geoip` 侧保持 MMDB 模式以免阉割 GEOIP 规则 | ✅ 保留 golang/host 仅参与编译，不进固件 |
| 10 | 剔除其它机型 | 仅 `CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_zn_m2=y`；删除 `JDCloud*.config`、`IPQ60XX.config`、`IPQ807X.config`、`x86-64.config`、`Packages.config` 及 8 个其它机型/软件包工作流、`Trigger-All-Workflows.yml`、`SDK-script.sh`；只保留 `Build-OpenWrt.yml` 与本专用工作流 | ✅ |
| 11 | 依赖项与冲突检查 | 见第四节；重点处理 `+pkg` 在 OpenWrt 中是 `select`（.config 里写 `=n` 挡不住），从包定义层断开 geo 强依赖 | ✅ |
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
| mosdns | `mosdns + luci-app-mosdns + geo2txt`（`sbwml/luci-app-mosdns@v5` 官方）；**不含** `v2ray-geoip/v2ray-geosite`，数据运行时下载 | `luci-app-mosdns` | `luci-i18n-mosdns-zh-cn` |
| Nikki | `nikki + luci-app-nikki`，官方 `nikkinikki-org/OpenWrt-nikki@main` 作为 feed 拉最新；`mihomo-meta`（`PROVIDES:=mihomo`，默认变体） | `luci-app-nikki` | `luci-i18n-nikki-zh-cn` |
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

- **mosdns / geo 数据**：官方 `luci-app-mosdns/Makefile` 的 `LUCI_DEPENDS` 含 `+v2ray-geoip +v2ray-geosite`；OpenWrt 中 `+pkg` 生成 `select`，因此只在 `.config` 写 `=n` 会被 `make defconfig` 重新选中。本轮按 token 精确摘除这两个依赖并做前置/后置校验（上游依赖行结构变化会 fail-fast），保留 `+mosdns +uclient-fetch +geo2txt +ucode`；`General.config` 同时把两包显式设 `=n`。官方 `mosdns.uc` 的 `update_geodat()` 从 Loyalsoldier/v2ray-rules-dat 的 latest release 下载 `geoip.dat`/`geosite.dat` 到 `/usr/share/v2ray` 并逐文件比对 sha256，`v2dat_dump()` 用 `geo2txt` 解包；`init.d` 在 `geo_auto_update=1` 时写 cron 每日 02:00 执行 `mosdns.uc update`。脚本对 `v2dat_dir`、`update_geodat()`、`geo2txt geoip`、cron 命令四处做只读锚点校验，上游结构变化直接终止构建而不静默降级。
- **Go 工具链**：`mosdns/geo2txt/mihomo/yq` 均为 Go 源码包，需要 `golang/host`，故保留 `laipeng668/packages@master` 的 Go 1.27 覆盖；feed 自带 Go 1.26 不够用。`golang/host` 只参与编译，不进固件。
- **Nikki**：官方 `nikki/Makefile` 依赖 `+ca-bundle +curl +yq firewall4 +ip-full +kmod-inet-diag +kmod-nft-socket +kmod-nft-tproxy +kmod-tun +kmod-dummy +mihomo`，General.config 已全部提供；`+mihomo` 由 `mihomo-meta`（`PROVIDES:=mihomo`、`DEFAULT_VARIANT:=1`）满足，并显式设 `mihomo-alpha=n` 避免与 `CONFLICTS` 冲突。
- **DNS 链**：`dnsmasq=n + dnsmasq-full=y` 避免双 DNS 服务；mosdns 默认 `enabled=0`、监听 `5335`，不会抢占 53 端口，启用后由 dnsmasq 转发到 5335，与 Nikki 的 nftables 规则不互相覆盖。
- **防火墙**：统一 `firewall4` / nftables；`miniupnpd-nftables` 为默认变体，显式 `miniupnpd-iptables=n`；不引入 iptables 系代理（PassWall / OpenClash 均 `=n`）。
- **NSS**：只裁 `kmod-qca-nss-drv-wifi-meshmgr`（WiFi）；`CONFIG_PACKAGE_sqm-scripts-nss=n` 与 NSS 驱动不冲突。
- **集客 AC / Lucky**：集客 AC 的 `LUCI_EXTRA_DEPENDS:=gecoosac (>=2.2.20251015)` 由同仓库 `gecoosac` 的 `2.2.20251015-5` 满足；`luci-app-lucky` 声明的旧 `luci-lib-*` 依赖由 `luci-compat` 兜底。
- **geo 数据依赖闭包**：断开 `luci-app-mosdns` 后，配置中所有 `=y` 包里已无第二处对 `v2ray-geoip/v2ray-geosite` 的强依赖；`nikki` 的 `DEPENDS` 不含 geo 数据包，PassWall/OpenClash 等 =n 且对应克隆块不触发。`immortalwrt/packages` 的 `net/v2ray-geodata/Makefile` 仅在 `CONFIG_PACKAGE_v2ray-geoip/geosite` 非空时下载数据，现两者 `=n`，固件与 `dl/` 都不会带上 `.dat`。
- **配置自身**：两个配置文件共 178 个 `CONFIG_` 符号（另有 8 行 `# ... is not set`），无重复符号、无同名 `=y` 与 `=n` 冲突；`package_enabled` 的 28 个条件块逐个比对，只有实际启用的插件会触发克隆，PassWall 块不触发（因此不会误删 `v2ray-geodata`）。
- **geosite 共享的依赖闭包**：Nikki 侧不再下载 `GeoSite.dat`，但 `luci-app-nikki`/`nikki` 的 `DEPENDS` 从未依赖 geo 数据包，缺这份文件不影响打包；mihomo 在 `-d` 目录按名读 `GeoSite.dat`，符号链接指向 mosdns 的 `/usr/share/v2ray/geosite.dat`，两者同格式同数据源，见第八节第 6 点。
- **geoip 侧不共享**：保留 mihomo 默认 MMDB 模式（`geoip.metadb` 由 mihomo 自行下载），不设置 `nikki.mixin.geoip_format`，避免 GEOIP 规则能力退化。

---

## 五、引用链接 / 上游仓库核验

- `git ls-remote` 逐项核验下列仓库与分支均存在：
  - 源码 `laipeng668/LibWrt@25.12-nss`；LibWrt `feeds.conf.default` 的全部 7 个 feed：`laipeng668/nss-packages@NSS-LibWrt`、`qosmio/sqm-scripts-nss`（默认 `main`）、`immortalwrt/packages@openwrt-25.12`、`immortalwrt/luci@openwrt-25.12`、`openwrt/routing|telephony|video@openwrt-25.12`
  - 脚本按需克隆：`laipeng668/packages@master`、`immortalwrt/packages@master`、`immortalwrt/luci@master`、`sbwml/luci-app-mosdns@v5`、`nikkinikki-org/OpenWrt-nikki@main`、`gdy666/luci-app-lucky@main`、`laipeng668/luci-app-gecoosac@main`、`eamonxg/luci-theme-aurora@master`、`eamonxg/luci-app-aurora-config@master`，以及仓库原有的 `jerrykuku/*`、`vernesong/OpenClash`、`laipeng668/luci-app-openlist2`、`NONGFAH/luci-app-athena-led` 等（本配置未启用，但链接仍有效）
- 网页链接：本 fork 仓库/Releases、`laipeng668/LibWrt`、`laipeng668/immortalwrt`、`haiibo/OpenWrt`、`openwrt/keyring` 及各插件 GitHub 仓库均返回 200；`lucky666.cn/docs/build-variants` 与 `release.66666.host/` 已通过页面读取确认内容可用（版本对照表、目录列表、apk 配套包均已核对），沙盒出口对其 curl 返回 403 属访问策略，不影响 GitHub Actions 构建；YouTube 教程与恩山帖子同样为沙盒策略 403，仅作资料链接保留。
- **包管理内置上游**：原 `Build-Packages` / `SDK-script.sh` 引用的 `downloads.openwrt.org` 与 `openwrt/keyring` 已随这两个文件一同删除，本分支不再引用；`keys/openwrt-build-system-1D53D1877742E911.asc` 经 `gpg --show-keys` 读得主指纹 `8A8BC12F46B836C0F9CDB36F1D53D1877742E911`，与原 README 声明一致。
- README 指向旧仓库的 Releases / LibWrt / `openwrt-6.x` 链接已改指本 fork 与现行仓库；`Roc-script.sh` 的固件署名链接改指 `Wu140360/openwrt-ci-roc/releases`。

---

## 六、本分支文件变更

- 新增：`configs/ZN-M2.NoWiFi.config`、`.github/workflows/ZN-M2-NoWiFi-Custom.yml`、`BUILD_REPORT.md`
- 修改：`configs/General.config`、`scripts/Roc-script.sh`、`.github/workflows/Build-OpenWrt.yml`（仅增加 `lucky_version` 输入透传）、`README.md`
- 维护：删除 hostupdater（`configs/General.config` 改 `=n` 并移入排除区、删 `Roc-script.sh` 克隆块、改工作流 Release 描述、更新本报告）
- 维护：让 Nikki 复用 mosdns 的 geosite.dat（详见第八节第 6 点；`Roc-script.sh` 增加 Nikki 运行结构只读校验、uci-defaults 增加符号链接与 `geox-url.geosite` 同源设置；不动两个 nft 文件）
- 维护：按 12 条要求重新修复（详见第八节）——`General.config` 去掉 `v2ray-geoip/geosite=y` 并显式 `=n`；`Roc-script.sh` 断开 `luci-app-mosdns` 的 geo 强依赖、打开官方每日更新、注入首次补齐用 `99-znm2-geodata` uci-defaults、删除重复的 `99-znm2-aurora` 并改校验主题包自带机制；`BUILD_REPORT.md` 同步更新。**不引入任何新包、不新增常驻服务**
- 删除：其它机型/软件包配置与工作流、`scripts/SDK-script.sh`
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region→16MB、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 主题包 uci-defaults 校验、golang 覆盖、mosdns/Nikki 官方源拉取、geo 数据包依赖断开 + 官方运行时更新与首次补齐、Nikki 运行结构校验 + geosite 共享链接、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

## 七、触发编译（当前未执行）

确认无误后，在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，分支选 `zn-m2-nowifi-nss-aurora`，`lucky_version` 保持 `auto` 即可。
编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-FullNSS` Tag，含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。

---

## 八、本轮独立核查与实现说明（未采用被丢弃提交）

被回滚的 8 个提交未被验证，本轮不复用其代码，而是直接读上游源码后按 12 条要求重新实现，并用真实上游文件副本在沙盒中模拟执行了新增脚本块（含负向用例）。

**1. IP 地址库不进固件（第 7 条）+ 不阉割功能（第 9 条）**
- 上游 `sbwml/luci-app-mosdns@v5` 的 `luci-app-mosdns/Makefile`：`LUCI_DEPENDS:=+mosdns +uclient-fetch +v2ray-geoip +v2ray-geosite +geo2txt +ucode`；`immortalwrt/packages@openwrt-25.12` 的 `net/v2ray-geodata` 把 `.dat` 装到 `/usr/share/v2ray/`。这是 b491e1e 里 `=y` 的由来。
- 关键机制：OpenWrt 的 `DEPENDS` 中 `+pkg` 会变成 Kconfig `select`，**只在 `.config` 里改成 `=n` 无效**；必须改包定义。本轮按 token 摘除两个依赖，保留其余，前后都有 fail-fast 校验。
- 运行时更新的官方链路已逐行核对：`mosdns.uc update` → `update_geodat()`（Loyalsoldier latest release，sha256 比对后 `cp -a` 到 `/usr/share/v2ray`）→ `v2dat_dump()`（`geo2txt` 解包到 `/var/mosdns`）→ `UPDATE_FINISHED`；`init.d/mosdns` 的 `start_service` 先跑 `v2dat_dump`，`setcron` 在 `geo_auto_update=1` 时写 `0 2 * * * /usr/share/mosdns/mosdns.uc update`。所以把 UCI 默认 `geo_auto_update '0'` 改为 `'1'`，即"经常更新、不编译到固件"。
- 首次开机/升级后 `/usr/share/v2ray` 还没有 `.dat`，若此时启用 mosdns，官方 `v2dat_dump` 会得不到规则文件。故注入一个一次性 `files/etc/uci-defaults/99-znm2-geodata`：数据齐全则直接退出，否则后台最多重试 10 次（每次间隔 30 秒）调用官方 `update`，日志写 `/var/log/mosdns_geodat.log`。它不是新功能、不是常驻服务，只是保证"不内置数据"这一要求不导致功能缺损；sysupgrade 保留配置时该 uci-defaults 随新固件再次执行，数据会自动补齐。

**2. 默认主题不冗余（第 9 条）**
上游 `eamonxg/luci-theme-aurora@master` 自带 `root/etc/uci-defaults/30_luci-theme-aurora`，内容为 `set luci.themes.Aurora=/luci-static/aurora` + `set luci.main.mediaurlbase=/luci-static/aurora`。因此 b491e1e 自注入的 `99-znm2-aurora` 是重复动作，已删除；改为在编译期只读校验该文件的存在与设置语句，上游取消机制时构建直接失败。

**3. Nikki / mihomo 侧的 geo 机制（独立核查结论）**
- 官方 `nikki/Makefile` 的 `DEPENDS` 不含 geo 数据包；`mihomo-meta/Makefile` 只安装二进制。`mixin.uc` 按 `nikki.mixin.geoip_format / geosite_url / geox_auto_update` 生成 mihomo 的 `geodata-mode / geox-url / geo-auto-update`。
- mihomo 由 `nikki.init` 以 `-d "$RUN_DIR"` 启动，`RUN_DIR="$HOME_DIR/run"=/etc/nikki/run`。`constant/path.go` 的 `GeoSite()`/`GeoIP()`/`MMDB()` 都在该 homeDir 下按文件名（大小写不敏感）查找，缺失则由 `component/geodata/init.go` 下载到该目录；`geodata-loader` 默认 `memconservative`，`standard`/`memconservative` 都读 v2ray protobuf 的 `GeoSiteList`/`GeoIPList`。
- **geodata-mode 默认 false**：此时 GEOIP 规则走 `geoip.metadb`（MaxMind MMDB，支持任意国家码与 `telegram`/`google` 等服务分类），GEOSITE 规则走 `GeoSite.dat`。设为 true 才改用 `GeoIP.dat`。

**4. 独立发现并保留说明的一处边界（用户已确认暂时保持现状）**
Nikki 官方包内自带 `nikki/files/nftables/geoip_cn.nft`（145,764 字节 / 7,372 行）与 `geoip6_cn.nft`（36,935 字节 / 1,665 行），是**编译进固件的静态中国 IP 段 nftables 集合**，`hijack.ut` 仅在 `bypass_china_mainland_ip(=6)=1` 时 `include`。它们不是可运行时更新的 `geoip.dat/geosite.dat`，但确属"固件内静态 IP 段数据"（约 183 KB 未压缩）。删除会使 Nikki 的「绕过中国大陆 IP」选项失效，与第 9 条"不要为了精简阉割功能"冲突；且改动官方包内部文件属于高风险动作。按用户决定**暂时保持现状**，不做改动，也不纳入 geosite 共享方案。

**5. mosdns 与 Nikki 的地址库能否共用（本轮新增，独立核查后实施）**

**能共用的只有 `geosite.dat`，`geoip` 侧不能共用。** 依据：

| 项 | mosdns 侧 | Nikki / mihomo 侧 | 结论 |
|---|---|---|---|
| 文件格式 | v2ray protobuf `GeoSiteList`/`GeoIPList`（`geo2txt` 可解） | 同为 v2ray protobuf（`standard`/`memconservative` loader 读 `GeoSiteList`/`GeoIPList`） | ✅ 格式兼容 |
| geosite 数据源 | `Loyalsoldier/v2ray-rules-dat` `geosite.dat`，**12.22 MB**，基于 v2fly/domain-list-community 原样 + 增补 | 默认 `MetaCubeX/meta-rules-dat` `geosite.dat`，**4.20 MB**，同以 dlc 为基座 + 定制 | ✅ 可共用，且 mosdns 版标签更全 |
| geoip 数据源 | `Loyalsoldier/geoip` `geoip-only-cn-private.dat`，**0.27 MB**，仅 `cn`/`private` | 默认 MMDB 模式 `geoip.metadb` **8.21 MB**，支持任意国家码与服务分类 | ❌ 共用会阉割 GEOIP 规则 |
| 官方支持 | `Loyalsoldier/v2ray-rules-dat` README 明写适用于 mihomo，并给出 `geodata-mode: true` + `geox-url.geoip` 配置示例 | `mixin.uc` 暴露 `geosite_url` 等 UCI 项 | ✅ 有官方依据 |

- **「节省空间」的真实对象要说清**：上轮修复后两个 `.dat` 都不编译进固件，**共用不会减小固件体积**。省的是运行时 overlay 空间与重复下载：Nikki 原本会自行下载 4.20 MB 的 `GeoSite.dat`，共享后这 4.20 MB 和对应的一次下载被消除；`geoip.metadb`（8.21 MB）仍保留，因为换 DAT 模式需要 mosdns 改用 16.09 MB 的完整 `geoip.dat`（比现在多 15.82 MB），省下 8.21 MB 反而净多占约 7.6 MB，且 16 MB protobuf 载入内存比 MMDB 的 mmap 更耗资源 —— 不划算。
- **实施**（不照抄被回滚提交，独立实现）：uci-defaults `99-znm2-geodata` 在开机早期（早于 `nikki.init` 的 `START=99`）幂等创建 `/etc/nikki/run/GeoSite.dat` → `/usr/share/v2ray/geosite.dat`；把 `nikki.mixin.geosite_url` 设成与 mosdns 同源的 Loyalsoldier URL、显式关掉 `geox_auto_update`，由 mosdns 的 cron 统一更新；**不设置** `geoip_format`，保持 MMDB 模式。
- **防竞态**：若首次开机链接悬空（mosdns 数据尚未下完），mihomo 的 `InitGeoSite()` 会按 `geox-url` 下载并写入链接目标 `/usr/share/v2ray/geosite.dat`。因 URL 已设成同源，写进去的正是 mosdns 期望的版本，不会像默认 URL 那样把 4.20 MB 的 MetaCubeX 版灌进 mosdns 目录。该兜底路径没有 sha256 校验，但随后 mosdns 的 `update` 会用带 sha256 校验的同源最新版覆盖。
- **编译期只读校验**：核对 `nikki.init` 的 `-d "$RUN_DIR"`、`include.sh` 的 `RUN_DIR="$HOME_DIR/run"`、`mixin.uc` 的 `geox-url.geosite` 三处锚点，上游结构变化直接终止构建；用真实上游文件做了正向 + 3 个负向用例，均按预期通过 / fail-fast。uci-defaults 的 4 个场景（首次、重复、链接被普通文件替换、数据齐全快速退出）也已模拟验证。
- **不改动**：两个 nft 静态 IP 段文件按用户决定保持现状；不新增包、不新增常驻服务、不改 mihomo 启动参数、不改固件内数据。

**6. 验证记录**
- 用上游真实文件副本模拟执行新增脚本块：`LUCI_DEPENDS` 变为 `+mosdns +uclient-fetch +geo2txt +ucode`、`geo_auto_update` 变为 `'1'`、生成 `99-znm2-geodata` 且 `sh -n` 通过、Aurora 校验通过。
- 负向用例：把 `mosdns.uc` 的 `v2dat_dir` 改掉，块按预期输出 `Error: ... v2dat_dir changed` 并以非零码退出；`LUCI_DEPENDS` 缺失目标 token 时同样 fail-fast。
- `bash -n` 脚本、YAML 解析、配置符号冲突扫描、workflow_call 输入对齐、34 个 GitHub 仓库/分支组合与发布站/文档链接可用性均已复核。
- 本轮另用真实上游文件（含 `nikki.init`/`include.sh`/`mixin.uc`）跑过 Nikki 运行结构校验的正向与 3 个负向用例，并模拟了 uci-defaults 的 4 个幂等/竞态场景；`bash -n`、`sh -n`、YAML、配置符号冲突扫描复核通过。
