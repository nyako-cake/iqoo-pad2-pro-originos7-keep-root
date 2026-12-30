#!/system/bin/sh
#
# Switch an already-rooted DPD2329 OS7 B-slot device from a compatible
# older KSU install (the recorded case was SukiSU) to official KernelSU
# v3.3.2. Writes init_boot_b and replaces the KSU userspace; it does not
# touch /data/adb/modules or user data.
#
# Usage (positional arguments, run as root):
#   switch-to-official-ksu.sh <official-init_boot.img> <official-ksud> \
#     <expected-image-sha256> <expected-ksud-sha256> \
#     <expected-current-init_boot-sha256> <confirm: 1>
#
# The same values may be supplied through IMAGE, NEW_KSUD,
# EXPECTED_IMAGE_SHA, EXPECTED_KSUD_SHA, EXPECTED_CURRENT_IMAGE_SHA,
# and CONFIRM.
#
# Optional environment:
#   SLOT_SUFFIX=_b
#   SIZE_MB=8
#   BACKUP_DIR=/data/local/tmp/ksu-switch-backup
#   LOG=/data/local/tmp/switch_to_official_ksu.log
#
# IMPORTANT: Read the script before using it. There is no general rollback
# if the device loses power during the dd, or if a wrong image is forced
# past these checks by altering the expected hashes.
#

IMAGE=${IMAGE:-${1:-/data/local/tmp/ksu-official/init_boot_official_bundled.img}}
NEW_KSUD=${NEW_KSUD:-${2:-/data/local/tmp/ksud-official}}
EXPECTED_IMAGE_SHA=${EXPECTED_IMAGE_SHA:-${3:-}}
EXPECTED_KSUD_SHA=${EXPECTED_KSUD_SHA:-${4:-}}
EXPECTED_CURRENT_IMAGE_SHA=${EXPECTED_CURRENT_IMAGE_SHA:-${5:-}}
CONFIRM=${CONFIRM:-${6:-0}}
SLOT_SUFFIX=${SLOT_SUFFIX:-_b}
SIZE_MB=${SIZE_MB:-8}
BACKUP_DIR=${BACKUP_DIR:-/data/local/tmp/ksu-switch-backup}
LOG=${LOG:-/data/local/tmp/switch_to_official_ksu.log}

LIVE_KSUD=/data/adb/ksud
KSU_BIN=/data/adb/ksu/bin
FEATURE_CONFIG=/data/adb/ksu/.feature_config
ALLOWLIST=/data/adb/ksu/.allowlist
OLD_FEATURE="$FEATURE_CONFIG.before-official"

: > "$LOG" 2>/dev/null

log() {
    echo "$*"
    echo "$*" >> "$LOG" 2>/dev/null
}

IMAGE_TOUCHED=0
KSUD_TOUCHED=0
KSUD_BACKED_UP=0
BIN_BACKED_UP=0
ALLOWLIST_BACKED_UP=0
FEATURE_MOVED=0
BACKUP_IMAGE="$BACKUP_DIR/init_boot${SLOT_SUFFIX}.img"
BACKUP_KSUD="$BACKUP_DIR/ksud-before-official"
BACKUP_FEATURE="$BACKUP_DIR/feature_config"

restore_previous() {
    log "ROLLBACK: restoring previous init_boot and userspace"
    ROLLBACK_OK=1

    if [ "$IMAGE_TOUCHED" = "1" ] && [ -f "$BACKUP_IMAGE" ]; then
        dd if="$BACKUP_IMAGE" of="$DEV" bs=1048576 count="$SIZE_MB" 2>>"$LOG"
        sync
        RESTORED_IMAGE_SHA=$(dd if="$DEV" bs=1048576 count="$SIZE_MB" 2>/dev/null | sha256sum | awk '{print $1}')
        log "ROLLBACK: init_boot_sha=$RESTORED_IMAGE_SHA"
        [ "$RESTORED_IMAGE_SHA" = "$CURRENT_IMAGE_SHA" ] || ROLLBACK_OK=0
    fi

    if [ "$KSUD_TOUCHED" = "1" ] && [ "$KSUD_BACKED_UP" = "1" ]; then
        cp -f "$BACKUP_KSUD" "$LIVE_KSUD" || ROLLBACK_OK=0
        chmod 755 "$LIVE_KSUD" || ROLLBACK_OK=0
        RESTORED_KSUD_SHA=$(sha256sum "$LIVE_KSUD" 2>/dev/null | awk '{print $1}')
        log "ROLLBACK: ksud_sha=$RESTORED_KSUD_SHA"
        [ "$RESTORED_KSUD_SHA" = "$CURRENT_KSUD_SHA" ] || ROLLBACK_OK=0
    fi

    if [ "$KSUD_TOUCHED" = "1" ] && [ "$BIN_BACKED_UP" = "1" ]; then
        mkdir -p "$KSU_BIN" || ROLLBACK_OK=0
        cp -a "$BACKUP_DIR/ksu-bin/." "$KSU_BIN/" || ROLLBACK_OK=0
    fi

    if [ "$KSUD_TOUCHED" = "1" ] && [ "$ALLOWLIST_BACKED_UP" = "1" ]; then
        cp -f "$BACKUP_DIR/allowlist" "$ALLOWLIST" || ROLLBACK_OK=0
    fi

    if [ "$FEATURE_MOVED" = "1" ]; then
        if [ -f "$BACKUP_FEATURE" ]; then
            cp -f "$BACKUP_FEATURE" "$FEATURE_CONFIG" || ROLLBACK_OK=0
        fi
        rm -f "$OLD_FEATURE" 2>/dev/null
    fi

    if [ "$ROLLBACK_OK" = "1" ]; then
        log "ROLLBACK_OK"
    else
        log "ROLLBACK_INCOMPLETE: stop and use the offline partition backup"
    fi
}

fail_switch() {
    log "FAIL: $*"
    restore_previous
    log "END rc=1 enforce=$(getenforce 2>/dev/null)"
    exit 1
}

is_sha() {
    [ "${#1}" -eq 64 ] || return 1
    case "$1" in *[!0-9a-f]*) return 1 ;; esac
    return 0
}

[ "$CONFIRM" = "1" ] || { echo "Refusing to write without explicit CONFIRM=1 / final argument 1" >&2; exit 2; }
[ "$(id -u)" = "0" ] || { echo "Refusing: not uid 0" >&2; exit 2; }
[ "$(getenforce 2>/dev/null)" = "Enforcing" ] || { echo "Refusing: SELinux is not Enforcing" >&2; exit 2; }
case "$SLOT_SUFFIX" in
    _a|_b) ;;
    *) echo "Refusing: SLOT_SUFFIX must be _a or _b" >&2; exit 2 ;;
esac
ACTUAL_SLOT=$(getprop ro.boot.slot_suffix 2>/dev/null)
[ "$ACTUAL_SLOT" = "$SLOT_SUFFIX" ] || { echo "Refusing: current slot '$ACTUAL_SLOT' != '$SLOT_SUFFIX'" >&2; exit 2; }
[ "$SIZE_MB" -gt 0 ] 2>/dev/null || { echo "Refusing: SIZE_MB must be a positive integer" >&2; exit 2; }

log "START official KSU switch"
log "slot=$ACTUAL_SLOT enforce=$(getenforce 2>/dev/null)"

[ -n "$IMAGE" ] || fail_switch "official image path is empty"
[ -n "$NEW_KSUD" ] || fail_switch "official ksud path is empty"
[ -f "$IMAGE" ] || fail_switch "official image not found: $IMAGE"
[ -f "$NEW_KSUD" ] || fail_switch "official ksud not found: $NEW_KSUD"
[ -f "$LIVE_KSUD" ] || fail_switch "existing $LIVE_KSUD not found; this script expects an already-rooted KSU install"

is_sha "$EXPECTED_IMAGE_SHA" || fail_switch "EXPECTED_IMAGE_SHA must be 64 lowercase hex characters"
is_sha "$EXPECTED_KSUD_SHA" || fail_switch "EXPECTED_KSUD_SHA must be 64 lowercase hex characters"
is_sha "$EXPECTED_CURRENT_IMAGE_SHA" || fail_switch "EXPECTED_CURRENT_IMAGE_SHA must be 64 lowercase hex characters"

DEV="/dev/block/by-name/init_boot${SLOT_SUFFIX}"
[ -b "$DEV" ] || fail_switch "block device is missing: $DEV"

EXPECTED_BYTES=$((SIZE_MB * 1048576))
IMAGE_BYTES=$(wc -c < "$IMAGE" 2>/dev/null | tr -d '[:space:]')
[ "$IMAGE_BYTES" = "$EXPECTED_BYTES" ] || fail_switch "official image size is '$IMAGE_BYTES', expected '$EXPECTED_BYTES'"

IMAGE_SHA=$(sha256sum "$IMAGE" 2>/dev/null | awk '{print $1}')
NEW_KSUD_SHA=$(sha256sum "$NEW_KSUD" 2>/dev/null | awk '{print $1}')
CURRENT_KSUD_SHA=$(sha256sum "$LIVE_KSUD" 2>/dev/null | awk '{print $1}')
CURRENT_IMAGE_SHA=$(dd if="$DEV" bs=1048576 count="$SIZE_MB" 2>/dev/null | sha256sum | awk '{print $1}')

log "image_sha=$IMAGE_SHA"
log "new_ksud_sha=$NEW_KSUD_SHA"
log "current_ksud_sha=$CURRENT_KSUD_SHA"
log "init_boot${SLOT_SUFFIX}_before=$CURRENT_IMAGE_SHA"

[ "$IMAGE_SHA" = "$EXPECTED_IMAGE_SHA" ] || fail_switch "official image SHA-256 mismatch"
[ "$NEW_KSUD_SHA" = "$EXPECTED_KSUD_SHA" ] || fail_switch "official ksud SHA-256 mismatch"

NEW_VERSION=$("$NEW_KSUD" --version 2>&1 | head -n 1)
[ "$NEW_VERSION" = "ksud 3.3.2 (uapi: 7)" ] || fail_switch "refusing non-v3.3.2 ksud: $NEW_VERSION"

if [ "$CURRENT_IMAGE_SHA" = "$EXPECTED_IMAGE_SHA" ] && [ "$CURRENT_KSUD_SHA" = "$EXPECTED_KSUD_SHA" ]; then
    log "ALREADY_OFFICIAL: image and ksud already match the requested target; nothing changed"
    exit 0
fi

[ "$CURRENT_IMAGE_SHA" = "$EXPECTED_CURRENT_IMAGE_SHA" ] || fail_switch "current init_boot SHA-256 mismatch; refusing to overwrite an unexpected image"

mkdir -p "$BACKUP_DIR" || fail_switch "cannot create backup directory: $BACKUP_DIR"
mkdir -p "$BACKUP_DIR/ksu-bin" || fail_switch "cannot create userspace backup directory"

BACKUP_DD_RC=0
dd if="$DEV" of="$BACKUP_IMAGE" bs=1048576 count="$SIZE_MB" 2>>"$LOG" || BACKUP_DD_RC=$?
sync
[ "$BACKUP_DD_RC" = "0" ] || fail_switch "failed to back up current init_boot"
[ -f "$BACKUP_IMAGE" ] || fail_switch "init_boot backup file is missing"
BACKUP_IMAGE_SHA=$(sha256sum "$BACKUP_IMAGE" 2>/dev/null | awk '{print $1}')
[ "$BACKUP_IMAGE_SHA" = "$CURRENT_IMAGE_SHA" ] || fail_switch "init_boot backup SHA-256 mismatch"

cp -f "$LIVE_KSUD" "$BACKUP_KSUD" || fail_switch "failed to back up current ksud"
KSUD_BACKED_UP=1
[ "$(sha256sum "$BACKUP_KSUD" | awk '{print $1}')" = "$CURRENT_KSUD_SHA" ] || fail_switch "ksud backup SHA-256 mismatch"

if [ -d "$KSU_BIN" ]; then
    cp -a "$KSU_BIN/." "$BACKUP_DIR/ksu-bin/" || fail_switch "failed to back up /data/adb/ksu/bin"
    BIN_BACKED_UP=1
fi
if [ -f "$FEATURE_CONFIG" ]; then
    cp -f "$FEATURE_CONFIG" "$BACKUP_FEATURE" || fail_switch "failed to back up feature config"
fi
if [ -f "$ALLOWLIST" ]; then
    cp -f "$ALLOWLIST" "$BACKUP_DIR/allowlist" || fail_switch "failed to back up allowlist"
    ALLOWLIST_BACKED_UP=1
fi
log "BACKUPS_DONE init_old_sha=$BACKUP_IMAGE_SHA ksud_old_sha=$CURRENT_KSUD_SHA"

IMAGE_TOUCHED=1
DD_OUT=$(dd if="$IMAGE" of="$DEV" bs=1048576 count="$SIZE_MB" 2>&1)
DD_RC=$?
log "DD_RC=$DD_RC"
log "$DD_OUT"
sync
AFTER_IMAGE_SHA=$(dd if="$DEV" bs=1048576 count="$SIZE_MB" 2>/dev/null | sha256sum | awk '{print $1}')
log "init_boot${SLOT_SUFFIX}_after_write=$AFTER_IMAGE_SHA"
if [ "$DD_RC" != "0" ] || [ "$AFTER_IMAGE_SHA" != "$EXPECTED_IMAGE_SHA" ]; then
    fail_switch "official init_boot write/readback failed"
fi

if [ -f "$FEATURE_CONFIG" ]; then
    mv -f "$FEATURE_CONFIG" "$OLD_FEATURE" || fail_switch "could not move the old feature config out of the way"
    FEATURE_MOVED=1
    log "old_feature_config=$OLD_FEATURE"
fi

KSUD_TOUCHED=1
log "Installing official KernelSU userspace"
"$NEW_KSUD" install >>"$LOG" 2>&1
INSTALL_RC=$?
log "INSTALL_RC=$INSTALL_RC"
[ "$INSTALL_RC" = "0" ] || fail_switch "official ksud install failed"
[ -f "$LIVE_KSUD" ] || fail_switch "official install did not create $LIVE_KSUD"

LIVE_KSUD_SHA=$(sha256sum "$LIVE_KSUD" 2>/dev/null | awk '{print $1}')
log "ksud_after_install=$LIVE_KSUD_SHA"
[ "$LIVE_KSUD_SHA" = "$EXPECTED_KSUD_SHA" ] || fail_switch "installed ksud SHA-256 mismatch"

LIVE_VERSION=$("$LIVE_KSUD" --version 2>&1 | head -n 1)
[ "$LIVE_VERSION" = "ksud 3.3.2 (uapi: 7)" ] || fail_switch "installed ksud reports unexpected version: $LIVE_VERSION"

sync
log "SWITCH_READY_FOR_REBOOT"
log "init_boot${SLOT_SUFFIX}=$AFTER_IMAGE_SHA"
log "ksud=$LIVE_KSUD"
log "official_ksud_version=$LIVE_VERSION"
log "END rc=0 enforce=$(getenforce 2>/dev/null)"
exit 0
