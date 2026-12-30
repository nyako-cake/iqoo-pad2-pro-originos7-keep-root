#!/system/bin/sh
#
# Run only as the final script of the CVE-2026-99491 helper:
#   WACOM_FINAL_SCRIPT=/data/local/tmp/write-init-boot.sh ...
# The helper opens a SELinux permissive window and execs this file with
# euid 0. This script writes one exact init_boot image, verifies the
# readback, and always attempts to restore SELinux Enforcing.
#
# Required environment:
#   IMG                    path to a complete image (default is not guessed)
#   EXPECTED_IMAGE_SHA     SHA-256 of IMG
#   EXPECTED_CURRENT_SHA   SHA-256 of the current slot partition
#
# Optional:
#   SLOT_SUFFIX=_b         expected current slot
#   SIZE_MB=8              bytes written = SIZE_MB * 1048576
#   LOG=/data/local/tmp/init_boot_write.log
#   STATUS=/data/local/tmp/init_boot_write.status
#

restore_enforcing() {
    echo 1 > /sys/fs/selinux/enforce 2>/dev/null
}
trap restore_enforcing EXIT

IMG=${IMG:-}
EXPECTED_IMAGE_SHA=${EXPECTED_IMAGE_SHA:-}
EXPECTED_CURRENT_SHA=${EXPECTED_CURRENT_SHA:-}
SLOT_SUFFIX=${SLOT_SUFFIX:-_b}
SIZE_MB=${SIZE_MB:-8}
LOG=${LOG:-/data/local/tmp/init_boot_write.log}
STATUS=${STATUS:-/data/local/tmp/init_boot_write.status}

: > "$LOG" 2>/dev/null

log() {
    echo "$*"
    echo "$*" >> "$LOG" 2>/dev/null
}

fail() {
    log "FAIL: $*"
    echo "PASS=0" > "$STATUS" 2>/dev/null
    restore_enforcing
    log "END rc=1 enforce=$(getenforce 2>/dev/null)"
    exit 1
}

case "$SLOT_SUFFIX" in
    _a|_b) ;;
    *) fail "SLOT_SUFFIX must be _a or _b" ;;
esac

[ -n "$IMG" ] || fail "IMG is not set"
[ -n "$EXPECTED_IMAGE_SHA" ] || fail "EXPECTED_IMAGE_SHA is not set"
[ -n "$EXPECTED_CURRENT_SHA" ] || fail "EXPECTED_CURRENT_SHA is not set"
[ "${#EXPECTED_IMAGE_SHA}" -eq 64 ] || fail "EXPECTED_IMAGE_SHA must be 64 hex characters"
[ "${#EXPECTED_CURRENT_SHA}" -eq 64 ] || fail "EXPECTED_CURRENT_SHA must be 64 hex characters"
case "$EXPECTED_IMAGE_SHA" in *[!0-9a-f]*) fail "EXPECTED_IMAGE_SHA is not lowercase hex" ;; esac
case "$EXPECTED_CURRENT_SHA" in *[!0-9a-f]*) fail "EXPECTED_CURRENT_SHA is not lowercase hex" ;; esac
case "$SIZE_MB" in ''|*[!0-9]*) fail "SIZE_MB must be a positive integer" ;; esac
[ "$SIZE_MB" -gt 0 ] || fail "SIZE_MB must be a positive integer"

[ "$(id -u)" = "0" ] || fail "must run with uid 0"

ACTUAL_SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null)
[ "$ACTUAL_SLOT" = "$SLOT_SUFFIX" ] || fail "current slot is '$ACTUAL_SLOT', expected '$SLOT_SUFFIX'"

DEV="/dev/block/by-name/init_boot${SLOT_SUFFIX}"
[ -b "$DEV" ] || fail "block device is missing: $DEV"
[ -f "$IMG" ] || fail "image is missing: $IMG"

log "START uid=$(id -u) euid=$(id -u) ctx=$(cat /proc/self/attr/current 2>/dev/null) enforce=$(getenforce 2>/dev/null)"
log "SLOT=$ACTUAL_SLOT"
log "IMG=$IMG"
log "DEV=$DEV"
log "SIZE_MB=$SIZE_MB"

EXPECTED_BYTES=$((SIZE_MB * 1048576))
FILE_BYTES=$(wc -c < "$IMG" 2>/dev/null | tr -d '[:space:]')
[ "$FILE_BYTES" = "$EXPECTED_BYTES" ] || fail "image size is '$FILE_BYTES', expected '$EXPECTED_BYTES'"

IMG_SHA=$(sha256sum "$IMG" 2>/dev/null | awk '{print $1}')
log "IMG_SHA=$IMG_SHA"
[ "$IMG_SHA" = "$EXPECTED_IMAGE_SHA" ] || fail "source image SHA-256 mismatch"

CURRENT_SHA=$(dd if="$DEV" bs=1048576 count="$SIZE_MB" 2>/dev/null | sha256sum | awk '{print $1}')
log "BEFORE_SHA=$CURRENT_SHA"
[ "$CURRENT_SHA" = "$EXPECTED_CURRENT_SHA" ] || fail "current partition SHA-256 mismatch; refusing to overwrite an unexpected image"

DD_OUT=$(dd if="$IMG" of="$DEV" bs=1048576 count="$SIZE_MB" 2>&1)
DD_RC=$?
log "DD_RC=$DD_RC"
log "$DD_OUT"
sync

AFTER_SHA=$(dd if="$DEV" bs=1048576 count="$SIZE_MB" 2>/dev/null | sha256sum | awk '{print $1}')
log "AFTER_SHA=$AFTER_SHA"

if [ "$DD_RC" != "0" ] || [ "$AFTER_SHA" != "$EXPECTED_IMAGE_SHA" ]; then
    fail "write/readback failed; do not treat the partition as valid"
fi

echo "PASS=1" > "$STATUS" 2>/dev/null
restore_enforcing
ENFORCE_NOW=$(getenforce 2>/dev/null)
log "INIT_BOOT_B_WRITE_PASS"
log "END rc=0 enforce=$ENFORCE_NOW"

if [ "$ENFORCE_NOW" != "Enforcing" ]; then
    log "WARN: SELinux is not Enforcing after cleanup; reboot before doing anything else"
    exit 1
fi

exit 0
