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
                }, [ 'Built by Roc $(date "+%Y-%m-%d %H:%M:%S")' ])\n \
            ]),#" "$luci_system_js"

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
# 与 mosdns v5 官方构建（go1.27 SDK）、nikki 的 mihomo/yq 等 Go 源码包一致，
# 避免用 feed 自带的 Go 1.26 编译失败。golang/host 只参与编译，不进入固件。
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

# 默认主题由主题包自带的 uci-defaults 设置，不另行注入，避免重复 uci-defaults。
# 上游若取消该机制则直接失败，而不是静默产出主题不对的固件。
aurora_defaults="feeds/luci/themes/luci-theme-aurora/root/etc/uci-defaults/30_luci-theme-aurora"
if [ ! -f "$aurora_defaults" ] || ! grep -q 'set luci.main.mediaurlbase=/luci-static/aurora' "$aurora_defaults"; then
  echo "Error: Aurora theme no longer sets the default mediaurlbase; review theme handling" >&2
  exit 1
fi
echo "default LuCI theme -> Aurora (theme package uci-defaults)"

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
# geoip.dat / geosite.dat 不编译进固件，改由官方 mosdns.uc update 运行时下载最新版。
if package_enabled luci-app-mosdns mosdns; then
  clone_repository https://github.com/sbwml/luci-app-mosdns v5 package/mosdns-src
  for d in luci-app-mosdns mosdns geo2txt; do
    rm -rf "package/$d"
    mv "package/mosdns-src/$d" "package/$d"
  done
  rm -rf package/mosdns-src

  mosdns_luci_mk="package/luci-app-mosdns/Makefile"
  mosdns_uci="package/luci-app-mosdns/root/etc/config/mosdns"
  mosdns_init="package/luci-app-mosdns/root/etc/init.d/mosdns"
  mosdns_uc="package/luci-app-mosdns/root/usr/share/mosdns/mosdns.uc"

  # 1) 断开 LuCI 对 geo 数据包的强依赖。OpenWrt 的 "+pkg" 是 select，
  #    仅在 .config 里写 =n 挡不住，必须改包定义；按 token 精确摘除并校验。
  python3 - "$mosdns_luci_mk" <<'PYEOF'
import sys
p = sys.argv[1]
lines = open(p, encoding='utf-8').read().splitlines(keepends=True)
hits = [i for i, l in enumerate(lines) if l.startswith('LUCI_DEPENDS:=')]
if len(hits) != 1:
    raise SystemExit('Error: expected exactly one LUCI_DEPENDS line in ' + p)
i = hits[0]
tokens = lines[i].strip()[len('LUCI_DEPENDS:='):].split()
drop = ('+v2ray-geoip', '+v2ray-geosite')
missing = [t for t in drop if t not in tokens]
if missing:
    raise SystemExit('Error: mosdns LUCI_DEPENDS changed, missing ' + ','.join(missing))
lines[i] = 'LUCI_DEPENDS:=' + ' '.join(t for t in tokens if t not in drop) + '\n'
open(p, 'w', encoding='utf-8').writelines(lines)
print('mosdns LUCI_DEPENDS: geo packages detached (' + ' '.join(t for t in tokens if t not in drop) + ')')
PYEOF
  if grep -qE 'v2ray-geoip|v2ray-geosite' "$mosdns_luci_mk"; then
    echo "Error: mosdns LUCI_DEPENDS still pulls geo packages" >&2
    exit 1
  fi

  # 2) 打开官方自带的每日更新（init.d 写 crontab -> mosdns.uc update）
  sed -i "s/^\toption geo_auto_update '0'$/\toption geo_auto_update '1'/" "$mosdns_uci"
  [ "$(grep -c "option geo_auto_update '1'" "$mosdns_uci")" -eq 1 ] || {
    echo "Error: failed to enable mosdns geo auto update" >&2
    exit 1
  }
  grep -q '/usr/share/mosdns/mosdns.uc update' "$mosdns_init" || {
    echo "Error: mosdns init.d no longer schedules mosdns.uc update" >&2
    exit 1
  }

  # 3) 校验官方运行时下载/解包路径没变（结构变了就 fail-fast，不静默降级）
  grep -q "let v2dat_dir = '/usr/share/v2ray';" "$mosdns_uc" || {
    echo "Error: mosdns.uc v2dat_dir changed; geo handling needs review" >&2
    exit 1
  }
  grep -q 'function update_geodat()' "$mosdns_uc" || {
    echo "Error: mosdns.uc update_geodat() missing; runtime geo update needs review" >&2
    exit 1
  }
  grep -q 'geo2txt geoip' "$mosdns_uc" || {
    echo "Error: mosdns.uc no longer uses geo2txt; geo2txt selection needs review" >&2
    exit 1
  }

  # 4) 首次开机 / 升级后补齐 geo 数据 + 让 Nikki 复用 mosdns 的 geosite.dat。
  #    固件里没有 .dat；uci-defaults 在开机早期执行，早于 nikki.init(START=99)。
  mkdir -p files/etc/uci-defaults
  cat > files/etc/uci-defaults/99-znm2-geodata <<'EOF'
#!/bin/sh
# IP 地址库不进固件；缺失时后台取官方最新版（mosdns.uc update 自带 sha256 校验）。
# 并让 Nikki(mihomo) 复用 mosdns 的 geosite.dat，避免再下载一份 MetaCubeX 版。

GEO_DIR=/usr/share/v2ray
NIKKI_RUN=/etc/nikki/run
GEOSITE_URL="https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat"

# Nikki 的 geox-url.geosite 与 mosdns 同源；geox_auto_update 关闭，
# 由 mosdns 的 cron 统一更新，避免两侧互相覆盖。不改 geoip_format（保持 MMDB 模式）。
if [ -f /etc/config/nikki ]; then
  uci -q set nikki.mixin.geosite_url="$GEOSITE_URL"
  uci -q set nikki.mixin.geox_auto_update=0
  uci -q commit nikki
fi

# mihomo 以 -d /etc/nikki/run 启动，按名读该目录下的 GeoSite.dat。
# 幂等：已是正确的符号链接就跳过；普通文件（mihomo 自行下载过）则替换。
if [ -d "$NIKKI_RUN" ]; then
  if [ -L "$NIKKI_RUN/GeoSite.dat" ]; then
    [ "$(readlink "$NIKKI_RUN/GeoSite.dat")" = "$GEO_DIR/geosite.dat" ] || \
      ln -sfn "$GEO_DIR/geosite.dat" "$NIKKI_RUN/GeoSite.dat"
  else
    rm -f "$NIKKI_RUN/GeoSite.dat" "$NIKKI_RUN/geosite.dat"
    ln -s "$GEO_DIR/geosite.dat" "$NIKKI_RUN/GeoSite.dat"
  fi
fi

if [ -s "$GEO_DIR/geoip.dat" ] && [ -s "$GEO_DIR/geosite.dat" ]; then
  exit 0
fi
(
  for attempt in 1 2 3 4 5 6 7 8 9 10; do
    /usr/share/mosdns/mosdns.uc update >> /var/log/mosdns_geodat.log 2>&1 && break
    sleep 30
  done
) &
exit 0
EOF
  chmod +x files/etc/uci-defaults/99-znm2-geodata
  echo "geo database -> runtime latest (no data compiled into firmware)"
fi

### Nikki（官方 nikkinikki-org/OpenWrt-nikki main，作为 feed 拉取最新）###
# 官方 README 的编译方式就是 src-git 加到 feeds.conf.default；此处 clone 到 feeds/nikki，
# 末尾的 `feeds update -i -a` 会重建该 feed 索引，`feeds install -a` 安装其包定义。
# nikki 依赖的 +mihomo 由同 feed 的 mihomo-meta（PROVIDES:=mihomo，DEFAULT_VARIANT:=1）满足。
if package_enabled luci-app-nikki nikki; then
  if ! grep -q '^src-git nikki ' feeds.conf.default; then
    echo 'src-git nikki https://github.com/nikkinikki-org/OpenWrt-nikki.git;main' >> feeds.conf.default
  fi
  clone_repository https://github.com/nikkinikki-org/OpenWrt-nikki main feeds/nikki
fi

# Nikki 与 mosdns 共用 geosite.dat 前，先只读校验官方运行结构（变了就 fail-fast）。
# mihomo 由 nikki.init 以 `-d $RUN_DIR` 启动，geo 文件固定从该目录按名读取；
# geox-url.geosite 由 mixin.uc 从 UCI 的 nikki.mixin.geosite_url 生成。
if package_enabled luci-app-nikki nikki; then
  nikki_init="feeds/nikki/nikki/files/nikki.init"
  nikki_include="feeds/nikki/nikki/files/scripts/include.sh"
  nikki_mixin_uc="feeds/nikki/nikki/files/ucode/mixin.uc"
  grep -q '"$PROG -d \$RUN_DIR' "$nikki_init" || {
    echo "Error: nikki.init no longer starts mihomo with -d \$RUN_DIR; geo sharing needs review" >&2
    exit 1
  }
  grep -q 'RUN_DIR="\$HOME_DIR/run"' "$nikki_include" || {
    echo "Error: nikki RUN_DIR changed; geo sharing needs review" >&2
    exit 1
  }
  grep -qF "config['geox-url']['geosite']" "$nikki_mixin_uc" || {
    echo "Error: nikki mixin.uc no longer emits geox-url.geosite; geo sharing needs review" >&2
    exit 1
  }
  # 保持 mihomo 默认 MMDB 模式：不设置 nikki.mixin.geoip_format，
  # 否则 GEOIP 规则会退化到只有 cn/private 的精简 dat（第 9 条禁止阉割）。
  echo "nikki geo layout verified (-d \$RUN_DIR, geox-url.geosite)"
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
fi

if package_enabled luci-app-openclash; then
  rm -rf feeds/luci/applications/luci-app-openclash
  clone_repository https://github.com/vernesong/OpenClash master package/luci-app-openclash
fi

# 清理 PassWall 的 chnlist 规则文件
# echo "baidu.com"  > package/luci-app-passwall/luci-app-passwall/root/usr/share/passwall/rules/chnlist

./scripts/feeds update -i -a
./scripts/feeds install -a
