# 兆能 M2 无 WiFi 满血 NSS 固件 · 需求核查报告

- **操作分支**：`zn-m2-nowifi-nss-aurora`（新建，基于 `Wu140360/openwrt-ci-roc` master `b02bc67`；按要求未重复阅读 `laipeng668/openwrt-ci-roc`）
- **源码仓库**：`laipeng668/LibWrt` `25.12-nss`（已拉取并阅读 `feeds.conf.default`、`target/linux/qualcommax/*`、`scripts/feeds` 等）
- **编译工作流**：`.github/workflows/ZN-M2-NoWiFi-Custom.yml`，仅 `workflow_dispatch`，**push 不会触发编译**
- **Release Tag / 产物前缀**：`ZN-M2-NoWiFi-FullNSS`
- **当前状态**：已回滚到 `b491e1e`，按维护指令删除 hostupdater；**未触发任何编译**，等检查确认后再手动运行。
- **维护记录**：回滚丢弃 `e1575ff` 之后的 8 个提交；本轮仅做「删除 hostupdater」这一项改动，配置 / 脚本 / 工作流 / 报告四处同步清理，无其它功能增减。

---

## 一、12 条要求逐条核查

| # | 要求 | 落实方式 | 结论 |
|---|---|---|---|
| 1 | 完全不要 WiFi；取消 q6_region 预留 | `ZN-M2.NoWiFi.config` 把 `kmod-ath11k*`、`ath11k-firmware-*`、`ipq-wifi-zn_m2`、`wpad-*`、`hostapd-common`、`kmod-ath/mac80211/cfg80211`、`iw`、`wireless-regdb`、`wifi-scripts`、`kmod-qca-nss-drv-wifi-meshmgr` 全设 `=n`，并按仓库 `JDCloud.NoWiFi.config` 写法用 `-包名` 剔除机型包；`Roc-script.sh` 另从 `target/linux/qualcommax/Makefile` 的 `DEFAULT_PACKAGES` 裁掉 `wpad-openssl/kmod-ath11k*/wifi-meshmgr`、清空 `Device/zn_m2` 的 `DEVICE_PACKAGES`、把 `ipq6000-m2.dts` 的 `&wifi` 改为 `status="disabled"`；`Roc-script.sh` 重写 `ipq6018-512m.dtsi`：先摘除 `q6v5_wcss.memory-region` 引用并禁用该 remoteproc 节点，再 `/delete-node/ &q6_region` 取消 16MB 预留；同时把 `config-6.12` 的 `CONFIG_QCOM_Q6V5_WCSS=y` 改为 not set。`&nss_region` 与三个 dump/ramoops 保留区不动 | ✅ 已在真实上游文件副本上模拟执行新脚本片段（含负向 fail-fast），详见第八节 |
| 2 | 满血 NSS，排除 WiFi 部分 | `DEFAULT_PACKAGES` 中 17 个 `kmod-qca-nss-drv-*` 连同 `kmod-qca-nss-ecm`、`kmod-qca-nss-dp`、`kmod-nss-ifb` 全部保留，仅剔除 `wifi-meshmgr`；`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`（沿用本仓库 `IPQ60XX.config` 写法，非 WiFi 特性全部可用） | ✅ |
| 3 | USB3.0 挂 U 盘 | LibWrt `ipq6018-common.dtsi` 已把 `&usb2/&usb3/&ssphy_0/&qusb_phy_0/1` 设为 `okay`；配置补 `kmod-usb3`、`kmod-usb-dwc3(-qcom)`、`kmod-usb-storage(-extras/-uas)`、`block-mount`、`kmod-fs-vfat/exfat/ntfs3/ext4/f2fs`、`kmod-nls-cp437/iso8859-1/utf8/cp936`、`dosfstools`、`exfat-mkfs`、`exfat-fsck`、`usbutils/lsblk/blkid/fdisk/e2fsprogs/fstrim/hdparm` | ✅ 挂载页由 `block-mount + luci-mod-system` 提供，未装 diskman（与小满存储管理重复） |
| 4 | ttyd 终端 + 配置/调试工具 | `ttyd + luci-app-ttyd + luci-i18n-ttyd-zh-cn`；工具 `tmux/btop/nano-full/curl/ca-bundle/tcpdump/iperf3/ethtool/ip-full/coremark/usbutils/lsblk/blkid/fdisk/cfdisk/sgdisk/e2fsprogs/tune2fs/fstrim/hdparm/dmesg/mtr-nojson/nssinfo`（按要求用 btop 替换 htop；`btop` 来自 `immortalwrt/packages@openwrt-25.12` 的 `admin/btop` 1.4.7，依赖 `+libstdcpp` 由构建系统自动带入） | ✅ 各包已逐一在上游 feed / LibWrt `package/utils` 中核对定义存在 |
| 5 | Aurora 主题、全部插件有 LuCI 页、全简体中文 | `luci-theme-aurora + luci-app-aurora-config + luci-i18n-aurora-config-zh-cn`，并写 `files/etc/uci-defaults/99-znm2-aurora` 锁定默认主题；`CONFIG_LUCI_LANG_zh_Hans=y`、`zh_Hant` 关闭，`luci-i18n-base-zh-cn` 及各插件 zh-cn 语言包逐一显式开启 | ✅ 见第三节 |
| 6 | 齐全基本网络功能 | `ppp/ppp-mod-pppoe/luci-proto-ppp/luci-proto-ipv6/odhcp6c/odhcpd-ipv6only/firewall4/dnsmasq-full/ip-full/kmod-nft-tproxy/kmod-nft-socket/kmod-tun/kmod-inet-diag/kmod-dummy/yq/uclient-fetch/ucode` + NSS 默认包带来的 PPPoE/GRE/L2TPv2/PPTP/VXLAN/VLAN/Bridge/MAP-T/TUN6RD/TUNIPIP6/MATCH/MIRROR/IGS/Qdisc | ✅ |
| 7 | mosdns / Nikki / upnp / 集客AC / wireguard / nlbwmon / kms / lucky 小满（hostupdater 按后续维护指令删除） | 见第三节；mosdns 官方 `v5`、Nikki 官方 `main`、Lucky 小满动态最新版不写死版本号；hostupdater 已从选包、脚本克隆、Release 描述中全部移除 | ✅ |
| 8 | 常用配置维护测试 | `luci-app-firewall`、`luci-app-package-manager`、`luci-app-cpufreq`（target 默认包）及第 4 条工具集；`iperf3/tcpdump/mtr/ethtool/coremark` 覆盖测速、抓包、路由与 CPU 基准 | ✅ |
| 9 | 性能/稳定/降体积/不冗余/不阉割 | `CONFIG_CCACHE=y`、`zram-swap + LZ4`、`autocore`；`dnsmasq=n + dnsmasq-full=y` 去重；不编译 WiFi、不编译 PassWall/OpenClash/Aria2/nginx/DDNS/ACME/WoL/FRP/Samba/OpenList2 等计划外或与小满重复的包；`CONFIG_RUBY_ENABLE_YJIT` 不再需要（未启用 OpenClash/ruby）；保留 `laipeng668/packages@master` 的 Go 1.27 覆盖是因为 mosdns/Nikki/yq 确实需要 Go 源码编译，非计划外添加 | ✅ 保留 golang/host 仅参与编译，不进固件 |
| 10 | 剔除其它机型 | 仅 `CONFIG_TARGET_DEVICE_qualcommax_ipq60xx_DEVICE_zn_m2=y`；删除 `JDCloud*.config`、`IPQ60XX.config`、`IPQ807X.config`、`x86-64.config`、`Packages.config` 及 8 个其它机型/软件包工作流、`Trigger-All-Workflows.yml`、`SDK-script.sh`；只保留 `Build-OpenWrt.yml` 与本专用工作流 | ✅ |
| 11 | 依赖项与冲突检查 | 见第四节 | ✅ |
| 12 | 引用链接 / 包管理内置上游 | 见第五节 | ✅ |

---

## 二、硬件改动对应处理

- **512M 内存硬改**：`ipq6000-m2.dts` → `ipq6000-cmiot.dtsi` 已无条件 `#include "ipq6018-512m.dtsi"`。故不启用 `CONFIG_ATH11K_MEM_PROFILE_512M`（那是 ath11k 驱动内存档，WiFi 已整体移除）。
- **本分支额外回收 16MB**：本分支从 `2369956` 新建，专做 q6_region 取消档。旧固件实测 `0x4ab00000..0x4bafffff (16384 KiB)` 为 `q6_region`，内核看到完整 `524288K` DRAM、U-Boot 未额外预留，取消该 DT 节点即可让内核可用内存增加约 16MB（`450736K → 467120K`），具体依据与风险边界见第八节。
- **USB3.0 硬改**：在 DTS 已启用的基础上补齐内核驱动、文件系统与挂载/格式化工具。
- **96M 大分区 U-Boot**：本机型走 `Device/UbiFit`，UBI 卷自动适配 MTD 分区，**不写死** `CONFIG_TARGET_ROOTFS_PARTSIZE`。

---

## 三、插件来源 / LuCI 页面 / 简体中文

| 插件 | 包与来源 | LuCI 页面 | 简体中文 |
|---|---|---|---|
| mosdns | `mosdns + luci-app-mosdns + geo2txt`（`sbwml/luci-app-mosdns@v5` 官方）；`v2ray-geoip/v2ray-geosite` 来自 `immortalwrt/packages@openwrt-25.12` | `luci-app-mosdns` | `luci-i18n-mosdns-zh-cn` |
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

- **mosdns**：`luci-app-mosdns` 依赖 `+mosdns +uclient-fetch +v2ray-geoip +v2ray-geosite +geo2txt +ucode`；`mosdns/geo2txt/mihomo/yq` 均为 Go 源码包，需要 `golang/host`，故保留仓库原本的 `laipeng668/packages@master` golang 覆盖（Go 1.27，与 mosdns 官方 `release-build.yml` 使用的 `go1.27` SDK 一致）。feed 自带 Go 1.26 已核验不够用。
- **Nikki**：官方 `nikki/Makefile` 依赖 `+ca-bundle +curl +yq firewall4 +ip-full +kmod-inet-diag +kmod-nft-socket +kmod-nft-tproxy +kmod-tun +kmod-dummy +mihomo`，General.config 已全部提供；`+mihomo` 由 `mihomo-meta`（`PROVIDES:=mihomo`、`DEFAULT_VARIANT:=1`）满足，并显式设 `mihomo-alpha=n` 避免与 `CONFLICTS` 冲突。
- **DNS 链**：`dnsmasq=n + dnsmasq-full=y` 避免双 DNS 服务；mosdns 默认 `enabled=0`、监听 `5335`，不会抢占 53 端口，启用后由 dnsmasq 转发到 5335，与 Nikki 的 nftables 规则不互相覆盖。
- **防火墙**：统一 `firewall4` / nftables；`miniupnpd-nftables` 为默认变体，显式 `miniupnpd-iptables=n`；不引入 iptables 系代理（PassWall / OpenClash 均 `=n`）。
- **NSS**：只裁 `kmod-qca-nss-drv-wifi-meshmgr`（WiFi）；`CONFIG_PACKAGE_sqm-scripts-nss=n` 与 NSS 驱动不冲突。
- **集客 AC / Lucky**：集客 AC 的 `LUCI_EXTRA_DEPENDS:=gecoosac (>=2.2.20251015)` 由同仓库 `gecoosac` 的 `2.2.20251015-5` 满足；`luci-app-lucky` 声明的旧 `luci-lib-*` 依赖由 `luci-compat` 兜底。
- **配置自身**：两个配置文件共 178 个 `CONFIG_` 符号（另有 8 行 `# ... is not set`），无重复符号、无同名 `=y` 与 `=n` 冲突；`package_enabled` 的 27 个条件块逐个比对，只有实际启用的插件会触发克隆，PassWall 块不触发（因此不会误删 `v2ray-geodata`）。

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
- 本轮维护（取消档）：从 `2369956` 新建分支；`Roc-script.sh` 把 q6_region 由"缩到 16MB"改为"取消 + 禁用 q6v5_wcss + 关内核 WCSS 配置"，并新增 6 处上游只读锚点校验；工作流 Release 描述与本报告同步更新。不引入任何新包、不新增常驻服务、不改 mihomo/Nikki/mosdns/USB/NSS 相关配置
- 上一轮维护（基线自带）：删除 hostupdater（`configs/General.config` 改 `=n` 并移入排除区、删 `Roc-script.sh` 克隆块、改工作流 Release 描述、更新本报告）
- 删除：其它机型/软件包配置与工作流、`scripts/SDK-script.sh`
- 关键脚本动作：默认 IP `192.168.2.1`、hostname `Roc`、q6_region 取消（含 q6v5_wcss 禁用与内核 WCSS 配置关闭）、`&wifi` 禁用、`DEFAULT_PACKAGES` 去 WiFi、`Device/zn_m2` 包清空、Aurora 默认主题、golang 覆盖、mosdns/Nikki 官方源拉取、Lucky 小满动态版本与配套包核验、feeds 索引重建与安装。

---

## 七、触发编译与终验结果

在 `Actions` 页面手动运行 `ZN-M2-NoWiFi-Custom`，`Use workflow from` 选 `zn-m2-nowifi-nss-aurora-noq6`，`lucky_version` 保持 `auto` 即可（该工作流已在默认分支注册入口，仅手动触发、无 push/schedule）。

**本轮编译终验**：[运行 #53162445132](https://github.com/Wu140360/openwrt-ci-roc/actions/runs/53162445132)（`workflow_dispatch`，ref=`zn-m2-nowifi-nss-aurora-noq6`，HEAD `5cc5ca623a690a56059eeab4771246c615994643`，`lucky_version=auto`）结论 **success**。DTS 经内核编译步骤真实 dtc 处理通过，说明 `/delete-property/` 与 `/delete-node/` 组合无悬空引用；`Load Custom Configuration` 通过，说明 6 处上游锚点校验全部命中。产物发布到 `ZN-M2-NoWiFi-FullNSS` Tag（2027-01-01T03:54:36Z），Release 描述已显示「取消 q6_region 预留」，证实按本分支工作流定义运行。
编译约 1-2 小时，产物发布到本仓库 Releases 的 `ZN-M2-NoWiFi-FullNSS` Tag，含 `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin`、`factory.ubi`、`.config`、`.manifest`、`.third-party-sources.txt` 等。


---

## 八、q6_region 取消档专项核查（从 `2369956` 新建，不破坏系统功能）

### 1. 为什么要"四处联动"而不是只删节点

内核 `arch/arm64/boot/dts/qcom/ipq6018.dtsi`（Linux 6.12 + LibWrt `patches-6.12`）定义：

```
q6_region: memory@4ab00000 { reg = <0x0 0x4ab00000 0x0 0x5500000>; no-map; };
q6v5_wcss: remoteproc@cd00000 { compatible = "qcom,ipq6018-wcss-pil"; memory-region = <&q6_region>; ... };
```

`q6_region` 的**唯一消费者**是 `q6v5_wcss` 的 `memory-region`；全仓 `target/linux/qualcommax` 下没有第二处 `&q6_region` 引用（IPQ5018 机型的引用不在本分支编译范围，且本分支只编 `zn_m2`）。因此只 `/delete-node/ &q6_region;` 会让 dtc 报未定义引用，编译直接失败。本分支在 `ipq6018-512m.dtsi`（OpenWrt `files` 覆盖文件，先于其它 dtsi 被 include，label 可见）中按以下顺序处理：

1. `&q6v5_wcss { status = "disabled"; /delete-property/ memory-region; };` —— 先摘引用并禁用节点；
2. `/delete-node/ &q6_region;` —— 再删保留区节点；
3. `target/linux/qualcommax/config-6.12`：`CONFIG_QCOM_Q6V5_WCSS=y` → `# CONFIG_QCOM_Q6V5_WCSS is not set`，已无节点可绑定的 WCSS PIL 驱动不再编入。

### 2. 满血 NSS 不受影响（关键结论）

| 检查项 | 证据 | 结论 |
|---|---|---|
| NSS 内存区 | `target/linux/qualcommax/files/.../ipq6018-nss.dtsi` 只有 `memory-region = <&nss_region>;`；`0135-arm64-dts-qcom-ipq6018-add-NSS-reserved-memory.patch` 定义 `nss_region: memory@40000000`(16MB) | NSS 与 q6_region 是**两个互不引用的独立保留区** |
| 0135 补丁原意 | commit message 明确："despite NSS not being supported in OpenWrt the memory it usually uses needs to be reserved anyway for stability reasons" | `nss_region` 绝不能删，本分支完全没动 |
| NSS 驱动包 | `configs/ZN-M2.NoWiFi.config` + `General.config` 中 `kmod-qca-nss-drv-*`、`kmod-qca-nss-ecm/-dp`、`kmod-nss-ifb`、`CONFIG_NSS_FIRMWARE_VERSION_11_4=y` 全部沿用基线；`DEFAULT_PACKAGES` 只裁 WiFi 项 | 满血 NSS（排除 WiFi 部分）保持 |
| WiFi 侧 | `&wifi` 仍改为 `disabled`；`kmod-ath11k*` / `ipq-wifi-zn_m2` / `wpad-*` 仍全 `=n`；`q6v5_wcss` 额外禁用 | 完全无 WiFi |

社区 wired-only 补丁（禁用 `q6v5_wcss` + 关闭 WCSS 内核项）验证了这套组合可行，但**它同时删掉 `nss_region` 与整个 NSS 配置**，那部分与本需求冲突，未采用。

### 3. 内核 config 依赖闭包

`QCOM_Q6V5_WCSS`（Linux 6.12 `drivers/remoteproc/Kconfig`）为 `tristate` 带 prompt、`depends on`，**没有被其它符号 `select`**，故可安全设为 not set。它 `select` 的 8 个符号在 `config-6.12` 中全部**显式 `=y`**：`MFD_SYSCON`、`QCOM_MDT_LOADER`、`QCOM_PIL_INFO`、`QCOM_Q6V5_COMMON`、`QCOM_RPROC_COMMON`、`QCOM_SCM`、`QCOM_SMEM`、`RPMSG_QCOM_GLINK`（`QCOM_SYSMON`/`QCOM_AOSS_QMP` 本就 not set）。因此关闭 WCSS 不会连带改变 NSS、USB、加密、时钟等其它子系统的内核配置。`CONFIG_QCOM_Q6V5_COMMON` 是无 prompt 的 tristate（只能被 select），`make defconfig` 会自行重算，config 文件里那行 `=y` 保留不会造成冲突。

### 4. 其它保留区一律不动

`0135` 补丁添加的 `q6_etr_region`(0x50b00000,1MB)、`m3_dump_region`(0x50c00000,1MB)、`ramoops_region`(0x50d00000,1MB) 保持原位。理由：`ramoops` 提供崩溃日志，属于稳定性设施；前移三块到 `0x4bb/4bc/4bd00000` 虽能减少碎片（社区 nowifi dtsi 的做法），但属计划外改动且要改补丁/覆盖节点，收益仅是让连续可用区从 94MB/242MB 变成 322MB，对 512MB 机器无实际功能收益。按"稳定性第一、计划外的不要添加"不做。

### 5. 旧固件实测对照（用户提供）

```
0x0000000040000000..0x0000000040ffffff (16384 KiB) nss_region  ← 保留
0x000000004ab00000..0x000000004bafffff (16384 KiB) q6_region   ← 本分支取消
0x0000000050b00000..0x0000000050bfffff (1024 KiB)  q6_etr_dump ← 保留
0x0000000050c00000..0x0000000050cfffff (1024 KiB)  m3_dump     ← 保留
0x0000000050d00000..0x0000000050dfffff (1024 KiB)  ramoops     ← 保留
[    0.014432] Memory: 450736K/524288K available (... 70568K reserved, 0K cma-reserved)
```

分母 `524288K` 说明内核看到完整 512MB DRAM，9 个 nomap 区全部来自 DT `reserved-memory`，U-Boot 没有额外挖走 Q6 段；因此取消 DT 节点是真收益。预期取消后 `450736K → 467120K` available、`free` 的 MemTotal 约 444MB → 460MB，nomap 合计由约 44.0MB 降到约 28.0MB。刷机后应以 `dmesg | grep reserved`、`/proc/iomem`、`free -k`、`logread | grep -i nss` 复核。

### 6. 验证记录

- 用 LibWrt `25.12-nss` 真实文件副本（`ipq6018-512m.dtsi`、`ipq6018-nss.dtsi`、`0135`/`0906` 补丁、`config-6.12`、`ipq6000-cmiot.dtsi`、`ipq6000-m2.dts`）模拟执行新增脚本块：6 处锚点全部命中，生成的 `ipq6018-512m.dtsi` 含 `&q6v5_wcss` 禁用 + `/delete-property/ memory-region` + `/delete-node/ &q6_region`，`config-6.12` 中 WCSS 变为 not set。
- 负向用例：改动任一锚点（NSS 不再引用 `&nss_region`、`0135` 布局变化、`0906` 的 `qcom,rproc` 变化、`config-6.12` 已变更、覆盖文件 include 变化、文件缺失）均按预期 fail-fast，避免上游改版后静默留下悬空引用。
- `bash -n`、YAML 解析、配置符号冲突扫描、workflow_call 输入对齐复核通过；`/delete-node/ &label;` 与 `/delete-property/` 为 dtc 标准语法，最终由云编译的内核 DTS 编译步骤做真实终验。

### 7. 基线固有状态（非本分支引入）

本分支起点 `2369956` 是"回滚至 `b491e1e` 并移除 hostupdater"的基线，因此**不**包含后续两个提交（`698be738` 的 geo 库合规修复、`ce184aaf` 的 geosite.dat 共享）。基线仍存在：`v2ray-geoip=y` / `v2ray-geosite=y` 编译进固件、`99-znm2-aurora` 与主题包 uci-defaults 重复、Nikki 与 mosdns 的 geo 数据各自独立更新。这些是基线固有问题，与本次 q6 取消无关，本分支按"隔离变量"原则未改动；如需合并，须单独确认。


### 8. 编译终验结果补充

- 运行 #53162445132 完整步骤结论：`success`；内核 6.12 DTS 成功编译，证明 q6_region 删除后无未定义 label 引用，`CONFIG_QCOM_Q6V5_WCSS` 关闭未引发内核配置冲突。
- 产物（7 项资产均于 2027-01-01T17:24–17:25 UTC 更新；Tag 的 `published_at` 是滚动 Tag 首次发布时间，不代表本次资产时间）：
  - `libwrt-nowifi-ipq60xx-zn_m2-squashfs-sysupgrade.bin` — 67.98 MB
  - `libwrt-qualcommax-ipq60xx-zn_m2-squashfs-factory.ubi` — 70.50 MB
  - `ZN-M2-NoWiFi-FullNSS.config` — 0.31 MB
  - `ZN-M2-NoWiFi-FullNSS.config.buildinfo` — 0.00 MB
  - `ZN-M2-NoWiFi-FullNSS.manifest` — 0.01 MB
  - `ZN-M2-NoWiFi-FullNSS.Packages.tar.gz` — 79.07 MB
  - `ZN-M2-NoWiFi-FullNSS.third-party-sources.txt` — 0.00 MB
- Release 描述使用本分支工作流定义（含「取消 q6_region 预留」），确认 `workflow_dispatch` 的 `--ref` 生效。
- 7 项资产均带 `sha256` digest，元数据完整。沙盒出口对 Release 资产与 Actions Artifact 的下载域名返回 `403 No policy rule matched the request`，故无法下载 `.config`/`.manifest` 做字节级比对，本轮终验以运行步骤结论、资产元数据与分支文件内容为准。
- 体积对比上一版（`ce184aaf`）：sysupgrade `65.37 → 67.98 MB`（+2.61）、factory `67.88 → 70.50 MB`（+2.62）、`Packages.tar.gz` `74.66 → 79.07 MB`（+4.41）。这与本分支起点 `2369956` 仍把 `v2ray-geoip=y` / `v2ray-geosite=y` 编进固件（上一版已改为 `=n`）一致，也可能叠加第三方源每日更新；q6_region 取消本身只改 DT 几行，不影响固件体积。未做字节级确证，见第 7 点基线说明。
- `ipq6018-nss.dtsi` 复核：节点为 `qcom,nss-common` / `qcom,nss` / `qcom,nss-crypto` / `qcom,nss-macsec` 平台设备，只引用 `&nss_region`，无 `qcom,rproc`、无 firmware/remoteproc 依赖，与 `q6v5_wcss` 完全解耦；禁用 WCSS PIL 不影响 NSS 驱动路径。
- `ZN-M2-NoWiFi-FullNSS` 是滚动 Tag，本次上传已覆盖上一版固件文件。旧版（`zn-m2-nowifi-nss-aurora` / `ce184aaf`）仍可从运行 #53080931900 的 Artifact `firmware-ZN-M2-NoWiFi-FullNSS`（218343525 字节，2027-01-04T03:53:44Z 过期）取回；需要回退时请在此时间前下载。
- 沙盒网络出口对 `release.66666.host` / `lucky666.cn` 返回 403（区域限制），但 GitHub Actions runner 可正常解析 Lucky 小满版本，编译成功即为证据；仓库 README 与用户提供的页面内容亦可核对。
- 运行期效果（需刷机后复核）：`dmesg | grep reserved` 应不再出现 `0x4ab00000..0x4bafffff`，`Memory: ... available` 应比旧固件 `450736K/524288K` 多约 16384K；`free -k` 的 MemTotal 约 460MB；`logread | grep -i nss` 与 NSS 卸载/加速功能应正常；USB3.0 挂载 U 盘、ttyd、Aurora 中文界面照旧。
