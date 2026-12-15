#!/usr/bin/env bash
set -Eeuo pipefail

WORKSPACE="${GITHUB_WORKSPACE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DEVICE_CONFIG_FILE="${1:-${CONFIG_FILE:-}}"
GENERAL_CONFIG_FILE="${2:-${GENERAL_CONFIG_FILE:-configs/General.config}}"
GIT_CLONE_RETRY_COUNT="${GIT_CLONE_RETRY_COUNT:-3}"
THIRD_PARTY_SOURCES_FILE="${THIRD_PARTY_SOURCES_FILE:-$PWD/third-party-sources.txt}"

case "$GIT_CLONE_RETRY_COUNT" in
  '' | *[!0-9]* | 0)
    echo "Error: GIT_CLONE_RETRY_COUNT must be a positive integer" >&2
    exit 1
    ;;
esac

resolve_config_file() {
  local config_file="$1"

  if [ -f "$config_file" ]; then
    printf '%s\n' "$config_file"
  elif [ -f "$WORKSPACE/$config_file" ]; then
    printf '%s\n' "$WORKSPACE/$config_file"
  else
    echo "Error: configuration file was not found: $config_file" >&2
    return 1
  fi
}

CONFIG_FILES=()
if [ -n "$DEVICE_CONFIG_FILE" ]; then
  CONFIG_FILES+=("$(resolve_config_file "$DEVICE_CONFIG_FILE")")
elif [ -f .config ]; then
  # Keep direct invocations compatible with an existing OpenWrt .config.
  CONFIG_FILES+=("$PWD/.config")
else
  echo "Error: pass the device config as the first argument or CONFIG_FILE" >&2
  exit 1
fi
CONFIG_FILES+=("$(resolve_config_file "$GENERAL_CONFIG_FILE")")

config_symbol_enabled() {
  local symbol="$1"

  awk -v symbol="$symbol" '
    { sub(/\r$/, "") }
    $0 == symbol "=y" || $0 == symbol "=m" { enabled = 1; next }
    $0 == symbol "=n" || $0 == "# " symbol " is not set" { enabled = 0 }
    END { exit(enabled ? 0 : 1) }
  ' "${CONFIG_FILES[@]}"
}

target_device_package_enabled() {
  local package_name="$1"

  awk -v package_name="$package_name" '
    { sub(/\r$/, "") }
    /^CONFIG_TARGET_DEVICE_PACKAGES_[^=]+="/ {
      packages = $0
      sub(/^[^"]*"/, "", packages)
      sub(/"$/, "", packages)
      count = split(packages, values, /[[:space:]]+/)
      for (i = 1; i <= count; i++) {
        if (values[i] == package_name) {
          found = 1
        }
      }
    }
    END { exit(found ? 0 : 1) }
  ' "${CONFIG_FILES[@]}"
}

package_enabled() {
  local package_name

  for package_name in "$@"; do
    if config_symbol_enabled "CONFIG_PACKAGE_$package_name" || target_device_package_enabled "$package_name"; then
      return 0
    fi
  done

  return 1
}

clone_with_retry() {
  local target_dir="$1"
  local attempt
  shift

  for ((attempt = 1; attempt <= GIT_CLONE_RETRY_COUNT; attempt++)); do
    rm -rf "$target_dir"
    if git clone "$@" "$target_dir"; then
      return 0
    fi

    if [ "$attempt" -lt "$GIT_CLONE_RETRY_COUNT" ]; then
      echo "Git clone failed; retrying ($((attempt + 1))/$GIT_CLONE_RETRY_COUNT): ${*: -1}" >&2
      sleep $((attempt * 2))
    fi
  done

  echo "Error: git clone failed after $GIT_CLONE_RETRY_COUNT attempts: ${*: -1}" >&2
  return 1
}

record_git_revision() {
  local repo_url="$1"
  local branch="$2"
  local checkout_dir="$3"
  local commit
  local revision

  commit="$(git -C "$checkout_dir" rev-parse HEAD)"
  printf -v revision '%s\t%s\t%s' "$repo_url" "$branch" "$commit"
  grep -Fqx -- "$revision" "$THIRD_PARTY_SOURCES_FILE" || printf '%s\n' "$revision" >> "$THIRD_PARTY_SOURCES_FILE"
}

clone_repository() {
  local repo_url="$1"
  local branch="$2"
  local target_dir="$3"

  clone_with_retry "$target_dir" \
    --depth=1 \
    --no-tags \
    --branch "$branch" \
    --single-branch \
    "$repo_url"
  record_git_revision "$repo_url" "$branch" "$target_dir"
}

mkdir -p "$(dirname "$THIRD_PARTY_SOURCES_FILE")"
printf 'Repository\tBranch\tCommit\n' > "$THIRD_PARTY_SOURCES_FILE"

# 修改默认IP & 固件名称 & 编译署名和时间
sed -i 's/192.168.1.1/192.168.2.1/g' package/base-files/files/bin/config_generate
sed -i "s/hostname='.*'/hostname='Roc'/g" package/base-files/files/bin/config_generate
luci_system_js="feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/include/10_system.js"
firmware_version_anchor="_('Firmware Version'), (L.isObject(boardinfo.release) ? boardinfo.release.description + ' / ' : '') + (luciversion || ''),"
grep -Fq "$firmware_version_anchor" "$luci_system_js" || { echo "Error: LuCI firmware version anchor was not found in $luci_system_js" >&2; exit 1; }
# 每次编译都取构建当下的时间（workflow 已设 TZ=Asia/Shanghai），运行时求值，
# 不写死、不缓存；同时打印到构建日志并校验确实写入 10_system.js，便于逐次核对。
# 与 workflow 的「🧊 固件版本」栏共用同一个 BUILD_TIMESTAMP（Generate Variables 写入 GITHUB_ENV）；
# 本地直接运行脚本时没有该变量，则退化为自行取当下时间，不影响可重复性。
BUILD_TIMESTAMP="${BUILD_TIMESTAMP:-$(TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:%S')}"
echo "Build timestamp -> $BUILD_TIMESTAMP (Asia/Shanghai)"
sed -i "s#_('Firmware Version'), (L\.isObject(boardinfo\.release) ? boardinfo\.release\.description + ' / ' : '') + (luciversion || ''),# \
            _('Firmware Version'),\n \
            E('span', {}, [\n \
                (L.isObject(boardinfo.release)\n \
                ? boardinfo.release.description + ' / '\n \
                : '') + (luciversion || '') + ' / ',\n \
            E('a', {\n \
                href: 'https://github.com/Wu140360/openwrt-ci-roc/releases',\n \
                target: '_blank',\n \
                rel: 'noopener noreferrer'\n \
                }, [ 'Built by Roc $BUILD_TIMESTAMP' ])\n \
            ]),#" "$luci_system_js"
grep -Fq "Built by Roc $BUILD_TIMESTAMP" "$luci_system_js" || {
  echo "Error: build timestamp was not embedded in $luci_system_js" >&2
  exit 1
}

# 调整NSS驱动q6_region内存区域预留大小（ipq6018.dtsi默认85MB，ipq6018-512m.dtsi默认55MB，带WiFi至少54MB）
# 本固件完全无WiFi，取仓库给出的最小值 16MB=0x01000000；需要更大余量时改为
# 0x02000000(32MB) / 0x04000000(64MB) / 0x06000000(96MB)。
q6_dtsi="target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6018-512m.dtsi"
sed -i 's/reg = <0x0 0x4ab00000 0x0 0x[0-9a-f]\+>/reg = <0x0 0x4ab00000 0x0 0x01000000>/' "$q6_dtsi"
grep -q 'reg = <0x0 0x4ab00000 0x0 0x01000000>' "$q6_dtsi" || {
  echo "Error: q6_region shrink failed: $q6_dtsi" >&2
  exit 1
}
echo "q6_region -> 16MB (no WiFi)"

# 完全不要 WiFi：关闭 zn_m2 设备树里已启用的 &wifi 节点
m2_dts="target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-m2.dts"
if grep -q '^&wifi {' "$m2_dts"; then
  sed -i '/^&wifi {/,/^};/ s/status = "okay"/status = "disabled"/' "$m2_dts"
  grep -A4 '^&wifi {' "$m2_dts" | grep -q 'status = "disabled"' || {
    echo "Error: failed to disable &wifi node in $m2_dts" >&2
    exit 1
  }
  echo "wifi DT node -> disabled"
else
  echo "::warning::&wifi node not found in $m2_dts; WiFi packages are still excluded by config"
fi

# 从 target 级 DEFAULT_PACKAGES 裁掉 WiFi 与 NSS-WiFi 模块，避免 make defconfig 再设成 =m；
# 其余 kmod-qca-nss-drv-* / kmod-qca-nss-ecm / kmod-qca-nss-dp / kmod-nss-ifb 全部保留（满血 NSS）
qualcommax_makefile="target/linux/qualcommax/Makefile"
python3 - "$qualcommax_makefile" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
rm = ["wpad-openssl", "kmod-ath11k", "kmod-ath11k-ahb", "kmod-ath11k-pci", "kmod-qca-nss-drv-wifi-meshmgr"]
for k in rm:
    s = re.sub(r'(?<![\w-])' + re.escape(k) + r'(?![\w-])', '', s)
open(p, 'w', encoding='utf-8').write(s)
for k in rm:
    if re.search(r'(?<![\w-])' + re.escape(k) + r'(?![\w-])', s):
        raise SystemExit("Error: default package still present: " + k)
print("DEFAULT_PACKAGES: WiFi / NSS-WiFi entries stripped")
PY

# 清空 zn_m2 机型包列表里的 ipq-wifi-zn_m2（设备配置里也用 -ipq-wifi-zn_m2 兜底）
sed -i '/^define Device\/zn_m2/,/^endef/ s/DEVICE_PACKAGES := ipq-wifi-zn_m2/DEVICE_PACKAGES :=/' target/linux/qualcommax/image/ipq60xx.mk
if grep -A8 '^define Device/zn_m2' target/linux/qualcommax/image/ipq60xx.mk | grep -q 'ipq-wifi-zn_m2'; then
  echo "Error: zn_m2 DEVICE_PACKAGES still contains ipq-wifi-zn_m2" >&2
  exit 1
fi
echo "zn_m2 DEVICE_PACKAGES -> empty (no WiFi)"

# 默认 WebUI 主题 = Aurora：由 eamonxg/luci-theme-aurora 自带的
# root/etc/uci-defaults/30_luci-theme-aurora 设置 luci.themes.Aurora 与
# luci.main.mediaurlbase；本脚本不重复注入 uci-defaults，避免无条件覆盖
# 主题包的 PKG_UPGRADE 判断与 luci-app-aurora-config 的默认行为。
# 仅启用 Aurora、不启用 Argon，Aurora 即为唯一主题。

# 调节IPQ60XX的1.5GHz频率电压(从0.9375V提高到0.95V，过低可能导致不稳定，过高可能增加功耗和发热，具体数值需要根据实际情况调整)
# sed -i 's/opp-microvolt = <937500>;/opp-microvolt = <950000>;/' target/linux/qualcommax/patches-6.12/0038-v6.16-arm64-dts-qcom-ipq6018-add-1.5GHz-CPU-Frequency.patch

# Git稀疏克隆，只克隆指定目录到本地
git_sparse_clone() {
  local branch="$1"
  local repourl="$2"
  local repodir
  local sparse_path
  shift 2

  repodir="$(basename "${repourl%.git}")"
  clone_with_retry "$repodir" \
    --depth=1 \
    --no-tags \
    --branch "$branch" \
    --single-branch \
    --filter=blob:none \
    --sparse \
    "$repourl"
  (
    cd "$repodir"
    git sparse-checkout set "$@"
  )
  record_git_revision "$repourl" "$branch" "$repodir"

  for sparse_path in "$@"; do
    rm -rf "package/$(basename "$sparse_path")"
    mv "$repodir/$sparse_path" package/
  done
  rm -rf "$repodir"
}

# Aria2 & nginx & Go & DDNS & frp & UPnP & Wol
# 保留仓库原有的 golang 覆盖：laipeng668/packages@master 为 Go 1.27，
# 与 mosdns v5 官方构建（go1.27 SDK）一致，避免用 feed 自带的 Go 1.26 编译失败。
# golang/host 只参与编译，不进入固件。
rm -rf feeds/packages/lang/golang
git_sparse_clone master https://github.com/laipeng668/packages lang/golang
mv package/golang feeds/packages/lang/golang

if package_enabled luci-app-aria2 aria2; then
  rm -rf feeds/packages/net/aria2
  git_sparse_clone aria2 https://github.com/laipeng668/packages net/aria2
  mv package/aria2 feeds/packages/net/aria2
fi
if package_enabled ariang; then
  rm -rf feeds/packages/net/ariang
  git_sparse_clone ariang https://github.com/laipeng668/packages net/ariang
  mv package/ariang feeds/packages/net/ariang
fi

if package_enabled nginx nginx-full nginx-ssl luci-app-nginx; then
  rm -rf feeds/packages/net/nginx
  git_sparse_clone nginx https://github.com/laipeng668/packages net/nginx
  mv package/nginx feeds/packages/net/nginx
fi

if package_enabled luci-app-ddns ddns-scripts ddns-scripts-cloudflare; then
  rm -rf feeds/packages/net/ddns-scripts
  git_sparse_clone master https://github.com/laipeng668/packages net/ddns-scripts
  mv package/ddns-scripts feeds/packages/net/ddns-scripts
fi
if package_enabled luci-app-ddns; then
  rm -rf feeds/luci/applications/luci-app-ddns
  git_sparse_clone master https://github.com/laipeng668/luci applications/luci-app-ddns
  mv package/luci-app-ddns feeds/luci/applications/luci-app-ddns
fi

if package_enabled frp frpc frps luci-app-frpc luci-app-frps; then
  rm -rf \
    feeds/packages/net/frp
  git_sparse_clone frp-binary https://github.com/laipeng668/packages net/frp
  mv package/frp feeds/packages/net/frp
fi

frp_luci_paths=()
if package_enabled luci-app-frpc; then
  rm -rf feeds/luci/applications/luci-app-frpc
  frp_luci_paths+=(applications/luci-app-frpc)
fi
if package_enabled luci-app-frps; then
  rm -rf feeds/luci/applications/luci-app-frps
  frp_luci_paths+=(applications/luci-app-frps)
fi
if [ "${#frp_luci_paths[@]}" -gt 0 ]; then
  git_sparse_clone frp https://github.com/laipeng668/luci "${frp_luci_paths[@]}"
  for frp_luci_path in "${frp_luci_paths[@]}"; do
    mv "package/$(basename "$frp_luci_path")" "feeds/luci/$frp_luci_path"
  done
fi

if package_enabled luci-app-upnp miniupnpd; then
  rm -rf feeds/packages/net/miniupnpd
  git_sparse_clone master https://github.com/immortalwrt/packages net/miniupnpd
  mv package/miniupnpd feeds/packages/net/miniupnpd
fi
if package_enabled luci-app-upnp; then
  rm -rf feeds/luci/applications/luci-app-upnp
  git_sparse_clone master https://github.com/immortalwrt/luci applications/luci-app-upnp
  mv package/luci-app-upnp feeds/luci/applications/luci-app-upnp
fi

if package_enabled luci-app-wol; then
  rm -rf feeds/luci/applications/luci-app-wol
  git_sparse_clone master https://github.com/immortalwrt/luci applications/luci-app-wol
  mv package/luci-app-wol feeds/luci/applications/luci-app-wol
fi

# Themes and standalone applications. A config application pulls in its theme as a dependency.
if package_enabled luci-theme-argon luci-app-argon-config; then
  rm -rf feeds/luci/themes/luci-theme-argon
  clone_repository https://github.com/jerrykuku/luci-theme-argon master feeds/luci/themes/luci-theme-argon
fi
if package_enabled luci-app-argon-config; then
  rm -rf feeds/luci/applications/luci-app-argon-config
  clone_repository https://github.com/jerrykuku/luci-app-argon-config master feeds/luci/applications/luci-app-argon-config
fi

if package_enabled luci-theme-aurora luci-app-aurora-config; then
  rm -rf feeds/luci/themes/luci-theme-aurora
  clone_repository https://github.com/eamonxg/luci-theme-aurora master feeds/luci/themes/luci-theme-aurora
fi
if package_enabled luci-app-aurora-config; then
  rm -rf feeds/luci/applications/luci-app-aurora-config
  clone_repository https://github.com/eamonxg/luci-app-aurora-config master feeds/luci/applications/luci-app-aurora-config
fi

if package_enabled luci-app-openlist2 openlist2; then
  clone_repository https://github.com/laipeng668/luci-app-openlist2 main package/openlist2
fi

if package_enabled luci-app-lucky lucky; then
  clone_repository https://github.com/gdy666/luci-app-lucky main package/luci-app-lucky

  # Lucky「小满」不在本仓库及上游源码里（上游 lucky/Makefile 为标准版 3.5.0）。
  # 每次构建从 https://release.66666.host/ 动态解析最新稳定版（排除 beta/测试版），
  # 下载 arm64 小满 tar.gz，改写 lucky/Makefile；不写死 3.8.1，后续自动跟进。
  # 可用 workflow 输入 lucky_version 指定版本；auto 为自动。
  lucky_makefile="package/luci-app-lucky/lucky/Makefile"
  mkdir -p dl

  resolve_lucky_versions() {
    curl -fsSL --retry 3 --retry-delay 3 --max-time 60 https://release.66666.host/ | \
      python3 -c '
import re, sys
v = set(re.findall(r"v([0-9]+\.[0-9]+\.[0-9]+)(?![0-9A-Za-z])", sys.stdin.read()))
for x in sorted(v, key=lambda s: [int(i) for i in s.split(".")], reverse=True):
    print(x)
'
  }

  LUCKY_VERSION="${LUCKY_VERSION:-auto}"
  if [ -z "$LUCKY_VERSION" ] || [ "$LUCKY_VERSION" = "auto" ]; then
    mapfile -t lucky_candidates < <(resolve_lucky_versions)
  else
    lucky_candidates=("$LUCKY_VERSION")
  fi
  if [ "${#lucky_candidates[@]}" -eq 0 ]; then
    echo "Error: cannot resolve Lucky version list from release.66666.host" >&2
    exit 1
  fi

  lucky_version=""
  lucky_tarball=""
  for v in "${lucky_candidates[@]}"; do
    tarball="lucky_${v}_Linux_arm64_xiaoman.tar.gz"
    url="https://release.66666.host/v${v}/${v}_xiaoman/${tarball}"
    echo "Lucky xiaoman candidate: $url"
    if curl -fL --retry 2 --retry-delay 3 --max-time 300 -o "dl/$tarball" "$url"; then
      lucky_version="$v"
      lucky_tarball="$tarball"
      break
    fi
    rm -f "dl/$tarball"
  done
  if [ -z "$lucky_version" ]; then
    echo "Error: no downloadable Lucky xiaoman release found" >&2
    exit 1
  fi
  echo "Lucky xiaoman version: $lucky_version"

  # 校验文件与二进制同目录；取到 64 位 sha256 就本地核对，否则 PKG_HASH:=skip
  lucky_hash=""
  if curl -fsSL --retry 2 --max-time 60 -o "dl/lucky_${lucky_version}_checksums.txt" \
      "https://release.66666.host/v${lucky_version}/${lucky_version}_xiaoman/checksums.txt"; then
    lucky_hash="$(grep -F "$lucky_tarball" "dl/lucky_${lucky_version}_checksums.txt" | grep -oE '[0-9a-fA-F]{64}' | head -n 1 || true)"
  fi
  if [ -n "$lucky_hash" ]; then
    echo "${lucky_hash}  dl/${lucky_tarball}" | sha256sum -c - || {
      echo "Error: Lucky xiaoman tarball checksum mismatch" >&2
      exit 1
    }
    echo "Lucky xiaoman sha256 verified: $lucky_hash"
  else
    echo "::warning::Lucky xiaoman checksums.txt unavailable; PKG_HASH will be skip"
  fi

  LUCKY_VERSION_VALUE="$lucky_version" LUCKY_HASH_VALUE="${lucky_hash:-skip}" \
    python3 - "$lucky_makefile" <<'PYEOF'
import os, re, sys
p = sys.argv[1]
version = os.environ["LUCKY_VERSION_VALUE"]
hash_value = os.environ["LUCKY_HASH_VALUE"]
with open(p, "r", encoding="utf-8") as f:
    text = f.read()
text = re.sub(r"^PKG_VERSION:=.*$", "PKG_VERSION:=" + version, text, flags=re.M)
text = re.sub(r"^PKG_SOURCE:=.*$", "PKG_SOURCE:=lucky_$(PKG_VERSION)_Linux_$(LUCKY_ARCH)_xiaoman.tar.gz", text, flags=re.M)
text = re.sub(r"^PKG_SOURCE_URL:=.*$", "PKG_SOURCE_URL:=https://release.66666.host/v$(PKG_VERSION)/$(PKG_VERSION)_xiaoman", text, flags=re.M)
text = re.sub(r"^PKG_HASH:=.*$", "PKG_HASH:=" + hash_value, text, flags=re.M)
with open(p, "w", encoding="utf-8") as f:
    f.write(text)
PYEOF
  grep -q '_xiaoman.tar.gz' "$lucky_makefile" || {
    echo "Error: Lucky xiaoman Makefile patch failed" >&2
    exit 1
  }
  echo "Lucky Makefile -> xiaoman $lucky_version (dynamic)"

  # 配套软件包：release.66666.host/v<版本>/apk/ 提供 luci-app-lucky-*.apk 与
  # luci-i18n-lucky-zh-cn-*.apk，apk/xiaoman/aarch64_cortex-a53/ 提供小满 lucky-*.apk。
  # 本固件不混装预编译 apk（会与源码包重复），但动态核验配套包可用，且版本不写死。
  companion_list="$(curl -fsSL --retry 2 --max-time 60 "https://release.66666.host/v${lucky_version}/apk/" || true)"
  if printf '%s' "$companion_list" | grep -qE 'luci-app-lucky.*\.apk|luci-i18n-lucky-zh-cn.*\.apk'; then
    echo "Lucky companion apk packages verified at https://release.66666.host/v${lucky_version}/apk/"
  else
    echo "::warning::Lucky companion apk listing unavailable; source-built LuCI packages are used"
  fi
  curl -fsSL --retry 2 --max-time 60 -o /dev/null \
    "https://release.66666.host/v${lucky_version}/apk/xiaoman/aarch64_cortex-a53/" || \
    echo "::warning::Lucky xiaoman apk directory unreachable; tar.gz from ${lucky_version}_xiaoman is used"
fi

if package_enabled luci-app-wechatpush; then
  rm -rf feeds/luci/applications/luci-app-wechatpush
  clone_repository https://github.com/tty228/luci-app-wechatpush master package/luci-app-wechatpush
fi

if package_enabled luci-app-oaf open-app-filter; then
  rm -rf feeds/luci/applications/luci-app-appfilter feeds/packages/net/open-app-filter
  clone_repository https://github.com/destan19/OpenAppFilter.git master package/OpenAppFilter
fi

if package_enabled luci-app-gecoosac gecoosac; then
  clone_repository https://github.com/laipeng668/luci-app-gecoosac main package/luci-app-gecoosac
fi

if package_enabled luci-app-athena-led luci-i18n-athena-led-zh-cn; then
  clone_repository https://github.com/NONGFAH/luci-app-athena-led main package/luci-app-athena-led
  chmod +x package/luci-app-athena-led/root/etc/init.d/athena_led package/luci-app-athena-led/root/usr/sbin/athena-led
fi

### mosdns（官方 sbwml/luci-app-mosdns v5，每次构建取分支最新提交）###
# 该仓库根目录直接带 luci-app-mosdns / mosdns / geo2txt 三个包目录。
# geo 规则库（v2ray-geoip / v2ray-geosite，来自 immortalwrt/packages 的 net/v2ray-geodata）
# 不编译进固件：数据经常更新，固件内旧版 .dat 纯占空间。官方 luci-app-mosdns 的
# LUCI_DEPENDS 用 + 强选这两个包，必须在此去掉，否则 make defconfig 会重新选中。
# 运行时由 mosdns 的 geo_auto_update（cron 调 /usr/share/mosdns/mosdns.uc update）
# 从 Loyalsoldier 的 latest release 下载 geoip.dat / geosite.dat 到 /usr/share/v2ray，
# 再用保留的 geo2txt 解包成 /var/mosdns/*.txt 供 mosdns.json 引用；不改任何 UCI 默认值。
if package_enabled luci-app-mosdns mosdns; then
  clone_repository https://github.com/sbwml/luci-app-mosdns v5 package/mosdns-src
  for d in luci-app-mosdns mosdns geo2txt; do
    rm -rf "package/$d"
    mv "package/mosdns-src/$d" "package/$d"
  done
  rm -rf package/mosdns-src

  mosdns_luci_makefile="package/luci-app-mosdns/Makefile"
  sed -i -E 's/ \+v2ray-geoip \+v2ray-geosite//' "$mosdns_luci_makefile"
  if grep -qE '\+v2ray-geoip|\+v2ray-geosite' "$mosdns_luci_makefile"; then
    echo "Error: failed to strip v2ray-geodata depends from $mosdns_luci_makefile" >&2
    exit 1
  fi
  grep -q 'LUCI_DEPENDS:=+mosdns +uclient-fetch +geo2txt +ucode' "$mosdns_luci_makefile" || {
    echo "Error: unexpected luci-app-mosdns LUCI_DEPENDS in $mosdns_luci_makefile" >&2
    exit 1
  }
  echo "luci-app-mosdns LUCI_DEPENDS -> v2ray-geoip/geosite removed (geo data fetched at runtime)"
fi

### Nikki feed 已随 PassWall2 替换一并移除（不再追加 src-git nikki、不再克隆 feeds/nikki）###
# 代理改由 Openwrt-Passwall/openwrt-passwall2@main 提供；mihomo-meta / yq / nikki 及
# luci-app-nikki / luci-i18n-nikki-zh-cn 在 General.config 中全部 =n。

### hostupdater（官方 GxxkX/hostupdater main，自带 LuCI 页面与 zh-cn 语言包）###
if package_enabled hostupdater; then
  clone_repository https://github.com/GxxkX/hostupdater main package/hostupdater

  # 每次 update / update-source / backup 都调 backup_hosts()，官方用
  # hosts.$(date +%Y%m%d_%H%M%S) 生成时间戳备份，定时更新久了会不断累积文件。
  # 改为固定名 hosts.latest 覆盖（只保留更新前那一份），并清理历史时间戳备份；
  # hosts.original 是首次安装时的原始 hosts 备份，唯一且被 merge_hosts /
  # do_restore / LuCI action_status 引用，必须保留；清理 glob hosts.[0-9]* 不会误伤它。
  hu_bin="package/hostupdater/files/usr/bin/hostupdater"
  hu_anchor='    cp "$HOSTS_FILE" "$BACKUP_DIR/hosts.$(date +%Y%m%d_%H%M%S)"'
  grep -qF "$hu_anchor" "$hu_bin" || {
    echo "Error: hostupdater backup_hosts() changed; keep-latest patch needs review" >&2
    exit 1
  }
  python3 - "$hu_bin" <<'PY'
import sys
p = sys.argv[1]
s = open(p, encoding='utf-8').read()
old = '    cp "$HOSTS_FILE" "$BACKUP_DIR/hosts.$(date +%Y%m%d_%H%M%S)"\n    log "已备份当前hosts文件"'
new = '''    cp "$HOSTS_FILE" "$BACKUP_DIR/hosts.latest"
    for old_backup in "$BACKUP_DIR"/hosts.[0-9]*; do
        [ -f "$old_backup" ] && rm -f "$old_backup"
    done
    log "已备份当前hosts文件（只保留最新一份）"'''
assert s.count(old) == 1, 'unexpected backup_hosts block'
s = s.replace(old, new, 1)
assert 'hosts.$(date' not in s, 'timestamp backup still present'
open(p, 'w', encoding='utf-8').write(s)
PY
  grep -qF 'cp "$HOSTS_FILE" "$BACKUP_DIR/hosts.latest"' "$hu_bin" || {
    echo "Error: failed to apply hostupdater keep-latest backup patch" >&2
    exit 1
  }
  sh -n "$hu_bin" || {
    echo "Error: hostupdater script syntax broken after patch" >&2
    exit 1
  }
  echo "hostupdater backup_hosts -> hosts.latest (keep latest only, prune timestamped backups)"
fi

### PassWall & OpenClash ###

if package_enabled luci-app-passwall luci-app-passwall2; then
  # 移除 OpenWrt Feeds 自带的核心库
  rm -rf feeds/packages/net/{xray-core,v2ray-geodata,sing-box,chinadns-ng,dns2socks,hysteria,ipt2socks,microsocks,naiveproxy,shadowsocks-libev,shadowsocks-rust,shadowsocksr-libev,simple-obfs,tcping,trojan-plus,tuic-client,v2ray-plugin,xray-plugin,geoview,shadow-tls}
  clone_repository https://github.com/Openwrt-Passwall/openwrt-passwall-packages main package/passwall-packages
fi

if package_enabled luci-app-passwall; then
  rm -rf feeds/luci/applications/luci-app-passwall
  clone_repository https://github.com/Openwrt-Passwall/openwrt-passwall main package/luci-app-passwall
fi

if package_enabled luci-app-passwall2; then
  rm -rf feeds/luci/applications/luci-app-passwall2
  clone_repository https://github.com/Openwrt-Passwall/openwrt-passwall2 main package/luci-app-passwall2

  # 仓库根目录只有 luci-app-passwall2/ 是实际包目录（根下无 Makefile），
  # 必须把该子目录提升为 package/luci-app-passwall2 本身，否则下面所有 Makefile /
  # 默认配置 / uci 脚本路径都会落空，且 OpenWrt 包扫描找不到该包。
  # record_git_revision 已在 clone_repository 内按原 target_dir 记录过 commit。
  mv package/luci-app-passwall2 package/pw2-repo-tmp
  mv package/pw2-repo-tmp/luci-app-passwall2 package/luci-app-passwall2
  rm -rf package/pw2-repo-tmp
  [ -f package/luci-app-passwall2/Makefile ] || {
    echo "Error: failed to lift luci-app-passwall2 package dir from cloned repo" >&2
    exit 1
  }

  pw2_makefile="package/luci-app-passwall2/Makefile"

  # (1) geo 规则库与 geoview 不编译进固件：官方 LUCI_DEPENDS 用 + 强选，
  #     写 =n 会被 make defconfig 拉回，必须在此精确删除。
  #     geo 数据由 mosdns 运行时下载最新版；geoview 走 LuCI「App Update」在线安装。
  sed -i -E '/^[[:space:]]*\+geoview \+v2ray-geoip \+v2ray-geosite \\$/d' "$pw2_makefile"
  if grep -qE '\+geoview|\+v2ray-geoip|\+v2ray-geosite' "$pw2_makefile"; then
    echo "Error: failed to strip geo depends from $pw2_makefile" >&2
    exit 1
  fi
  grep -q '^LUCI_DEPENDS:=+coreutils ' "$pw2_makefile" || {
    echo "Error: unexpected luci-app-passwall2 LUCI_DEPENDS in $pw2_makefile" >&2
    exit 1
  }
  grep -qE '^[[:space:]]*\+unzip[[:space:]]*$' "$pw2_makefile" || {
    echo "Error: luci-app-passwall2 LUCI_DEPENDS tail changed (expected +unzip)" >&2
    exit 1
  }

  # (2) 核心（xray / sing-box）不编译进固件：Basic Core 是非 optional choice，
  #     aarch64 默认 Basic_Core_All 且用 select 强制两个核心包；Kconfig 的 select
  #     会覆盖 .config 里的 =n，只写配置无效，必须删掉 choice 内 4 条 select。
  sed -i -E '/^[[:space:]]*select PACKAGE_(xray-core|sing-box)$/d' "$pw2_makefile"

  # (3) LibWrt 的 nftables 包只有 nftables-json / nftables-nojson 两个变体，
  #     没有 PACKAGE_nftables 符号；固件已由 nftables-json 提供 /usr/sbin/nft，
  #     删掉该 select 避免 Kconfig 未定义符号，也不影响 Nftables 透明代理。
  sed -i -E '/^[[:space:]]*select PACKAGE_nftables$/d' "$pw2_makefile"

  if grep -qE '^[[:space:]]*select PACKAGE_(xray-core|sing-box|nftables)$' "$pw2_makefile"; then
    echo "Error: failed to strip core selects from $pw2_makefile" >&2
    exit 1
  fi
  grep -q 'prompt "Basic Core"' "$pw2_makefile" || {
    echo "Error: luci-app-passwall2 Basic Core choice changed unexpectedly" >&2
    exit 1
  }
  echo "luci-app-passwall2 Makefile -> geo depends + core selects removed (cores via LuCI App Update)"

  # (4) geo 单一数据源引用校验（只读，不改任何默认值）：
  #     mosdns 的 mosdns.uc update 把 geoip.dat / geosite.dat 下载到 /usr/share/v2ray，
  #     PassWall2 默认 v2ray_location_asset 就是该目录，app.sh 会给 xray/sing-box 核心
  #     export V2RAY_LOCATION_ASSET / XRAY_LOCATION_ASSET，geoview 与规则页也读同路径。
  #     即两边天然引用同一份文件，无需软链接、无需改 UCI 默认设置。
  #     这里逐项校验上游源码未改变路径/来源，若上游更新导致失配则明确报错终止。
  pw2_default_config="package/luci-app-passwall2/root/usr/share/passwall2/0_default_config"
  pw2_app_sh="package/luci-app-passwall2/root/usr/share/passwall2/app.sh"
  pw2_geoview_lua="package/luci-app-passwall2/luasrc/model/cbi/passwall2/client/geoview.lua"
  pw2_rule_update="package/luci-app-passwall2/root/usr/share/passwall2/rule_update.lua"
  grep -qF "option v2ray_location_asset '/usr/share/v2ray/'" "$pw2_default_config" || {
    echo "Error: passwall2 default geo asset location changed; shared /usr/share/v2ray with mosdns broken" >&2
    exit 1
  }
  grep -qF "option geosite_url 'https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat'" "$pw2_default_config" || {
    echo "Error: passwall2 default geosite URL changed; no longer same source as mosdns" >&2
    exit 1
  }
  grep -qF 'export V2RAY_LOCATION_ASSET=$(config_n_get @global_rules[0] v2ray_location_asset "/usr/share/v2ray/")' "$pw2_app_sh" || {
    echo "Error: passwall2 app.sh no longer exports V2RAY_LOCATION_ASSET from global_rules" >&2
    exit 1
  }
  grep -qF 'export XRAY_LOCATION_ASSET=$V2RAY_LOCATION_ASSET' "$pw2_app_sh" || {
    echo "Error: passwall2 app.sh no longer exports XRAY_LOCATION_ASSET" >&2
    exit 1
  }
  grep -qF '"v2ray_location_asset") or "/usr/share/v2ray/"' "$pw2_geoview_lua" || {
    echo "Error: passwall2 geoview page no longer reads the shared geo dir" >&2
    exit 1
  }
  grep -qF '"v2ray_location_asset") or "/usr/share/v2ray/"' "$pw2_rule_update" || {
    echo "Error: passwall2 rule_update no longer targets the shared geo dir" >&2
    exit 1
  }
  echo "geo single-source OK: mosdns /usr/share/v2ray/{geoip,geosite}.dat referenced by passwall2 (no extra download)"
fi

if package_enabled luci-app-openclash; then
  rm -rf feeds/luci/applications/luci-app-openclash
  clone_repository https://github.com/vernesong/OpenClash master package/luci-app-openclash
fi

# 清理 PassWall 的 chnlist 规则文件
# echo "baidu.com"  > package/luci-app-passwall/luci-app-passwall/root/usr/share/passwall/rules/chnlist

./scripts/feeds update -i -a
./scripts/feeds install -a

### 修复 immortalwrt/packages@openwrt-25.12 的 rust host 构建：CI LLVM 产物已 404 ###
# 现象：shadowsocks-rust（luci-app-passwall2_INCLUDE_Shadowsocks_Rust_Client=y）拉起
# feeds/packages/lang/rust host 编译，其 HOST_CONFIGURE_ARGS 硬编码
# `--set=llvm.download-ci-llvm=true`，x.py 会去下载
# https://ci-artifacts.rust-lang.org/rustc-builds/<commit>/rust-dev-1.96.1-x86_64-unknown-linux-gnu.tar.xz
# 旧 CI 产物已被清理（4 次 curl 404），报 `ERROR: failed to download llvm from ci`，
# 最终 `package/feeds/packages/rust [host] failed to build` -> world Error 2。
# OpenWrt 官方 openwrt/packages 的 lang/rust/Makefile（master 与 openwrt-25.12）都是
# `--set=llvm.download-ci-llvm=false`（从源码构建 LLVM），immortalwrt 该分支改成 true 才会踩到。
# 这里在 feeds install 之后精确改回官方取值，不动版本号、不动其他配置。
if package_enabled luci-app-passwall2; then
  rust_makefile="feeds/packages/lang/rust/Makefile"
  if grep -qF -- '--set=llvm.download-ci-llvm=true' "$rust_makefile"; then
    sed 's/--set=llvm.download-ci-llvm=true/--set=llvm.download-ci-llvm=false/' "$rust_makefile" > "$rust_makefile.tmp"
    cat "$rust_makefile.tmp" > "$rust_makefile"
    rm -f "$rust_makefile.tmp"
    grep -qF -- '--set=llvm.download-ci-llvm=false' "$rust_makefile" || {
      echo "Error: failed to disable rust download-ci-llvm in $rust_makefile" >&2
      exit 1
    }
    echo "rust host build -> llvm.download-ci-llvm=false (OpenWrt official value; CI LLVM artifact 404)"
  elif grep -qF -- '--set=llvm.download-ci-llvm=false' "$rust_makefile"; then
    echo "rust host build -> llvm.download-ci-llvm already false (upstream fixed)"
  else
    echo "Error: rust Makefile llvm.download-ci-llvm setting changed; review before compiling" >&2
    exit 1
  fi
fi
