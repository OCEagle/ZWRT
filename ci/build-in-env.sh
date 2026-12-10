#!/usr/bin/env bash
# ZWRT zte/zx279133 build pipeline (runs inside the build container or on the runner).
# Required env: TARGET, SUBTARGET, DEVICE (DEVICE ignored when STAGE=toolchain)
# STAGE=full (default) | toolchain
set -euo pipefail
trap 'rc=$?; echo "::error::command failed (exit $rc): $BASH_COMMAND"' ERR
echo "== toolchain check =="
for c in bash make gcc git perl ccache rsync unzip wget; do printf "%-8s %s\n" "$c" "$(command -v "$c" || echo MISSING)"; done

: "${TARGET:?}"; : "${SUBTARGET:?}"
STAGE="${STAGE:-full}"
[ "$STAGE" = "full" ] && : "${DEVICE:?}"
FEED_GECOOSAC="${FEED_GECOOSAC:-https://github.com/laipeng668/luci-app-gecoosac.git}"
FEED_EASYTIER="${FEED_EASYTIER:-https://github.com/EasyTier/luci-app-easytier.git}"
FEED_VANTAGE="${FEED_VANTAGE:-https://github.com/anothaDev/luci-theme-vantage.git}"

log() { printf '\n=== %s ===\n' "$*"; }

log "feeds (built-in + gecoosac / easytier / vantage)"
[ -f feeds.conf ] || cp feeds.conf.default feeds.conf
sed -i '/gecoosac/d;/easytier/d;/vantage/d' feeds.conf
cat >> feeds.conf <<EOF
src-git gecoosac ${FEED_GECOOSAC}
src-git easytier ${FEED_EASYTIER}
src-git vantage ${FEED_VANTAGE}
EOF
./scripts/feeds update -a
./scripts/feeds install -a

# libffi 3.4.7 InstallDev workaround (see ci/patch-libffi.py)
python3 ci/patch-libffi.py || true

log "custom files (default theme = Vantage, zh_cn UI)"
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-zx279133-theme-vantage <<'UCI'
#!/bin/sh
# Runs after 99-zx279133-theme (Design migration) and wins on fresh installs.
if uci -q get luci.themes.Vantage >/dev/null; then
    uci -q set luci.main.mediaurlbase='/luci-static/vantage'
    uci -q set luci.main.zx279133_theme='design-v1'
    uci -q commit luci
fi
exit 0
UCI
chmod +x files/etc/uci-defaults/99-zx279133-theme-vantage

log "configure (${TARGET}/${SUBTARGET}/${DEVICE:-<toolchain>})"
cat >> .config <<EOF
CONFIG_TARGET_${TARGET}=y
CONFIG_TARGET_${TARGET}_${SUBTARGET}=y
EOF
if [ "$STAGE" = "full" ]; then
cat >> .config <<EOF
CONFIG_TARGET_${TARGET}_${SUBTARGET}_DEVICE_${DEVICE}=y
CONFIG_CCACHE=y
CONFIG_LUCI_LANG_zh_Hans=y
CONFIG_PACKAGE_luci-i18n-base-zh-cn=y
CONFIG_PACKAGE_luci-i18n-firewall-zh-cn=y
CONFIG_PACKAGE_luci-app-fwupdate=y
CONFIG_PACKAGE_luci-i18n-fwupdate-zh-cn=y
CONFIG_PACKAGE_luci-app-zte-iptv=y
CONFIG_PACKAGE_luci-i18n-zte-iptv-zh-cn=y
CONFIG_PACKAGE_luci-app-flowproxy=y
CONFIG_PACKAGE_luci-i18n-flowproxy-zh-cn=y
CONFIG_PACKAGE_gecoosac=y
CONFIG_PACKAGE_luci-app-gecoosac=y
CONFIG_PACKAGE_easytier-noweb=y
CONFIG_PACKAGE_luci-app-easytier=y
CONFIG_PACKAGE_luci-i18n-easytier-zh-cn=y
CONFIG_PACKAGE_luci-theme-vantage=y
CONFIG_PACKAGE_luci-app-vantage=y
CONFIG_PACKAGE_luci-i18n-vantage-zh-cn=y
CONFIG_PACKAGE_luci-i18n-vantage-theme-zh-cn=y
CONFIG_PACKAGE_iperf3=y
CONFIG_PACKAGE_tcpdump=y
CONFIG_PACKAGE_htop=y
CONFIG_PACKAGE_curl=y
CONFIG_PACKAGE_nano=y
CONFIG_PACKAGE_rsync=y
EOF
fi
make defconfig

if [ "$STAGE" = "toolchain" ]; then
  log "toolchain only"
  make tools/install toolchain/install -j"${JOBS:-$(nproc)}"
  log "toolchain done"
  exit 0
fi

log "verify selection"
grep -E '^CONFIG_TARGET_(zte|zte_zx279133)' .config | sort
grep -q "^CONFIG_TARGET_${TARGET}_${SUBTARGET}_DEVICE_${DEVICE}=y" .config || {
  echo "::error::device symbol not selected"; grep -E '^CONFIG_TARGET_' .config; exit 1; }
for p in luci-app-fwupdate luci-i18n-fwupdate-zh-cn luci-app-zte-iptv luci-i18n-zte-iptv-zh-cn \
         luci-app-flowproxy luci-i18n-flowproxy-zh-cn \
         luci-app-gecoosac easytier-noweb luci-app-easytier luci-i18n-easytier-zh-cn \
         luci-theme-vantage luci-app-vantage luci-i18n-vantage-zh-cn luci-i18n-vantage-theme-zh-cn \
         iperf3 tcpdump htop curl nano rsync; do
  grep -q "^CONFIG_PACKAGE_$p=y" .config || { echo "::error::package $p not selected"; exit 1; }
done

if [ -z "${MAKE_TARGET:-}" ]; then
  log "download"
  make download -j8 || make download -j1 V=s
fi

log "build"
set -o pipefail
make -j"${JOBS:-$(nproc)}" ${V:+V=$V} ${MAKE_TARGET:-world} 2>&1 | tee -a build.log

log "done"
ls -lh bin/targets/${TARGET}/${SUBTARGET}/ || true
