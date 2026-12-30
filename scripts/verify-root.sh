#!/system/bin/sh
#
# Read-only verification for the recorded DPD2329 OS7 + official KernelSU
# v3.3.2 end state. Run as root:
#   su -c 'sh /data/local/tmp/verify-root.sh [expected-init_boot-sha256]'
#
# The optional argument checks /dev/block/by-name/init_boot<slot> against the
# expected SHA-256. This script never queries the serial number or IMEI, never
# prints raw cmdline or user filenames, and never reads user file contents.
#

EXPECTED_INIT_BOOT_SHA=${1:-}
EXPECTED_BUILD=DPD2350E_A_17.3.5.9.W10
PASS=0
FAIL=0
SEL=""
BUILD=""
SLOT=""

ok() {
    PASS=$((PASS + 1))
    echo "[ok] $*"
}

bad() {
    FAIL=$((FAIL + 1))
    echo "[FAIL] $*"
}

warn() {
    echo "[warn] $*"
}

info() {
    echo "[info] $*"
}

if [ "$(id -u)" != "0" ]; then
    echo "[FAIL] run this script as root" >&2
    exit 1
fi

echo "=== boot ==="
BOOT_COMPLETED=$(getprop sys.boot_completed 2>/dev/null)
SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null)
BUILD=$(getprop ro.vivo.build.version 2>/dev/null)
FINGERPRINT=$(getprop ro.build.fingerprint 2>/dev/null)
KERNEL=$(uname -r 2>/dev/null)
SEL=$(getenforce 2>/dev/null)

echo "boot_completed=$BOOT_COMPLETED"
echo "slot=$SLOT"
echo "build=$BUILD"
echo "fingerprint=$FINGERPRINT"
echo "kernel=$KERNEL"
echo "selinux=$SEL"
echo "uid_context=$(cat /proc/self/attr/current 2>/dev/null)"

[ "$BOOT_COMPLETED" = "1" ] && ok "boot completed" || bad "boot not completed"
[ "$SEL" = "Enforcing" ] && ok "SELinux is Enforcing" || bad "SELinux is not Enforcing"
[ "$BUILD" = "$EXPECTED_BUILD" ] && ok "build matches $EXPECTED_BUILD" || warn "build differs from the recorded $EXPECTED_BUILD"
case "$KERNEL" in
    6.1.172*) ok "kernel is the recorded 6.1.172 series" ;;
    *) warn "kernel differs from the recorded 6.1.172 series" ;;
esac

echo "=== security ==="
VBS=$(getprop ro.boot.verifiedbootstate 2>/dev/null)
LOCKED=$(getprop ro.boot.flash.locked 2>/dev/null)
VBSTATE=$(getprop ro.boot.vbmeta.device_state 2>/dev/null)
echo "verifiedbootstate=$VBS"
echo "flash.locked=$LOCKED"
echo "vbmeta.device_state=$VBSTATE"
if [ "$VBS" = "orange" ] && [ "$LOCKED" = "0" ] && [ "$VBSTATE" = "unlocked" ]; then
    ok "Bootloader remains unlocked (expected; do not relock)"
else
    bad "Bootloader state is not the recorded orange/unlocked state"
fi

echo "=== kernel module ==="
if grep -q '^kernelsu ' /proc/modules 2>/dev/null; then
    grep '^kernelsu ' /proc/modules
    ok "kernelsu module is loaded"
else
    bad "kernelsu module is not loaded"
fi

echo "=== ksud ==="
if [ -x /data/adb/ksud ]; then
    KSUD_VERSION=$(/data/adb/ksud --version 2>&1 | head -n 1)
    KSUD_DEBUG=$(/data/adb/ksud debug version 2>&1 | head -n 5)
    KSUD_SHA=$(sha256sum /data/adb/ksud 2>/dev/null | awk '{print $1}')
    echo "version=$KSUD_VERSION"
    echo "debug_version:"
    echo "$KSUD_DEBUG"
    echo "sha256=$KSUD_SHA"
    [ "$KSUD_VERSION" = "ksud 3.3.2 (uapi: 7)" ] && ok "ksud is official v3.3.2" || bad "ksud version is not the recorded 3.3.2"
    echo "$KSUD_DEBUG" | grep -q 'Kernel Version: 32767' && ok "kernel-side KSU version is 32767" || bad "kernel-side KSU version is not 32767"
else
    bad "/data/adb/ksud is missing or not executable"
fi

echo "=== features ==="
if [ -x /data/adb/ksud ]; then
    echo "--- su_compat ---"
    SU_COMPAT=$(/data/adb/ksud feature get su_compat 2>&1)
    echo "$SU_COMPAT"
    echo "$SU_COMPAT" | grep -q 'Status: enabled' && ok "su_compat is enabled" || bad "su_compat is not enabled"

    echo "--- kernel_umount ---"
    KERNEL_UMOUNT=$(/data/adb/ksud feature get kernel_umount 2>&1)
    echo "$KERNEL_UMOUNT"
    echo "$KERNEL_UMOUNT" | grep -q 'Status: enabled' && ok "kernel_umount is enabled" || warn "kernel_umount is not enabled"

    echo "--- shell_su_adb_only ---"
    SHELL_SU=$(/data/adb/ksud feature get shell_su_adb_only 2>&1)
    echo "$SHELL_SU"
    echo "$SHELL_SU" | grep -q 'Status: disabled' && ok "shell_su_adb_only is disabled" || warn "shell_su_adb_only is enabled"
fi

echo "=== su test ==="
if command -v su >/dev/null 2>&1; then
    SU_OUT=$(timeout 15 su -c 'id; getenforce; /data/adb/ksud --version' 2>&1)
    echo "$SU_OUT"
    if echo "$SU_OUT" | grep -q 'uid=0(root)' \
        && echo "$SU_OUT" | grep -q 'u:r:ksu:s0' \
        && echo "$SU_OUT" | grep -q 'Enforcing' \
        && echo "$SU_OUT" | grep -q 'ksud 3.3.2 (uapi: 7)'; then
        ok "su provides uid 0 / u:r:ksu:s0 / Enforcing / ksud 3.3.2"
    else
        bad "su did not return the expected root context and version"
    fi
else
    bad "su is not available from PATH"
fi

echo "=== su path ==="
if [ -e /system/./bin/su ]; then
    info "/system/./bin/su exists as a filesystem entry; official sucompat may still be active"
else
    info "/system/./bin/su is absent; /system/bin/su is supplied by official sucompat via /data/adb/ksud"
fi

echo "=== manager ==="
MANAGER_PATH=$(pm path me.weishu.kernelsu 2>/dev/null | head -n 1)
if [ -n "$MANAGER_PATH" ]; then
    echo "package_path=$MANAGER_PATH"
    dumpsys package me.weishu.kernelsu 2>/dev/null | grep -E 'versionName=|versionCode=' | head -n 4
    if dumpsys package me.weishu.kernelsu 2>/dev/null | grep -q 'versionName=v3.3.2'; then
        ok "manager package is v3.3.2"
    else
        bad "manager package version is not v3.3.2"
    fi
else
    bad "me.weishu.kernelsu is not installed"
fi

echo "=== init_boot ==="
if [ "$SLOT" = "_a" ] || [ "$SLOT" = "_b" ]; then
    INIT_DEV="/dev/block/by-name/init_boot${SLOT}"
    INIT_SHA=$(dd if="$INIT_DEV" bs=1048576 count=8 2>/dev/null | sha256sum | awk '{print $1}')
    echo "partition=$INIT_DEV"
    echo "sha256=$INIT_SHA"
    if [ -n "$EXPECTED_INIT_BOOT_SHA" ]; then
        [ "$INIT_SHA" = "$EXPECTED_INIT_BOOT_SHA" ] && ok "init_boot matches the supplied expected hash" || bad "init_boot SHA-256 mismatch"
    else
        warn "no expected init_boot hash supplied; compare the printed value yourself"
    fi
else
    bad "cannot determine current A/B slot"
fi

echo "=== modules ==="
TOTAL=0
DISABLED=0
for d in /data/adb/modules/*; do
    [ -d "$d" ] || continue
    TOTAL=$((TOTAL + 1))
    if [ -e "$d/disable" ]; then
        DISABLED=$((DISABLED + 1))
    fi
done
echo "module_dirs=$TOTAL disabled=$DISABLED"
info "module names and enabled state are intentionally not printed"

echo "=== user data directories ==="
for pair in "/data/media/0/DCIM:DCIM" "/data/media/0/Pictures:Pictures"; do
    DATA_DIR=${pair%%:*}
    LABEL=${pair##*:}
    if [ -d "$DATA_DIR" ]; then
        COUNT=$(find "$DATA_DIR" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l | tr -d '[:space:]')
        info "$LABEL exists; direct subdirectory count=$COUNT (including hidden directories)"
    else
        warn "$LABEL is missing"
    fi
done

echo "=== summary ==="
echo "PASS=$PASS FAIL=$FAIL"
echo "=== end ==="

[ "$FAIL" = "0" ] || exit 1
exit 0
