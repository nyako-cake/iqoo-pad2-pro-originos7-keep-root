#!/usr/bin/env bash
#
# Build the DPD2329-adapted CVE-2026-99491 helper from the in-repo source.
# The resulting ELF is for the exact OS7 17.3.5.9 / 6.1.172 build only.
#
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
WORK_DIR=${WORK_DIR:-"$ROOT/work"}
SRC=${WACOM_SRC_DIR:-"$ROOT/src/wacom-dpd2329"}
OUT=${1:-"$WORK_DIR/wacom-dpd2329"}
ANDROID_API=${ANDROID_API:-35}

say() {
    printf '%s\n' "$*"
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

mkdir -p "$WORK_DIR"
[ -f "$SRC/main.c" ] || die "adapted source not found under $SRC"
say "Source: $SRC"

CC_BIN=${CC:-}
if [ -z "$CC_BIN" ]; then
    NDK=${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}
    [ -n "$NDK" ] || die "set ANDROID_NDK_HOME (or ANDROID_NDK_ROOT), or set CC to an aarch64 Android clang"
    [ -d "$NDK/toolchains/llvm/prebuilt" ] || die "invalid Android NDK path: $NDK"

    case "$(uname -s)" in
        Linux*) DEFAULT_HOST_TAG="linux-x86_64" ;;
        Darwin*) DEFAULT_HOST_TAG="darwin-x86_64" ;;
        MINGW*|MSYS*|CYGWIN*) DEFAULT_HOST_TAG="windows-x86_64" ;;
        *) DEFAULT_HOST_TAG="" ;;
    esac
    HOST_TAG=${NDK_HOST_TAG:-$DEFAULT_HOST_TAG}
    [ -n "$HOST_TAG" ] || die "unsupported host; set NDK_HOST_TAG to the directory under toolchains/llvm/prebuilt"

    BIN="$NDK/toolchains/llvm/prebuilt/$HOST_TAG/bin"
    if [ -x "$BIN/aarch64-linux-android${ANDROID_API}-clang" ]; then
        CC_BIN="$BIN/aarch64-linux-android${ANDROID_API}-clang"
    elif [ -x "$BIN/aarch64-linux-android${ANDROID_API}-clang.cmd" ]; then
        CC_BIN="$BIN/aarch64-linux-android${ANDROID_API}-clang.cmd"
    else
        die "aarch64-linux-android${ANDROID_API}-clang not found under $BIN; set CC or adjust ANDROID_API/NDK_HOST_TAG"
    fi
fi

[ -x "$CC_BIN" ] || [ -f "$CC_BIN" ] || die "compiler is not executable: $CC_BIN"
mkdir -p "$(dirname -- "$OUT")"

# Some Windows NDK installations cannot use the inherited user TEMP from a
# Bash/PowerShell child. Use a known writable directory inside work/ instead.
TEMP_BUILD_DIR="$WORK_DIR/tmp"
mkdir -p "$TEMP_BUILD_DIR"
export TMPDIR="$TEMP_BUILD_DIR"
if command -v cygpath >/dev/null 2>&1; then
    TMPDIR_WIN=$(cygpath -w "$TEMP_BUILD_DIR")
    export TMP="$TMPDIR_WIN"
    export TEMP="$TMPDIR_WIN"
else
    export TMP="$TEMP_BUILD_DIR"
    export TEMP="$TEMP_BUILD_DIR"
fi

say "Building $OUT with $CC_BIN"
"$CC_BIN" -O2 -std=gnu11 -static -fno-stack-protector -fno-pic -I"$SRC" \
    -Wall -Wextra -Werror \
    -Wl,--gc-sections -Wl,-s -Wl,--build-id=none -Wl,-z,norelro \
    "$SRC/main.c" "$SRC/util.c" "$SRC/uaf.c" "$SRC/trace.c" \
    "$SRC/cred.c" "$SRC/ksu.c" "$SRC/vr.c" "$SRC/selinux.c" \
    -o "$OUT"

if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$OUT"
elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$OUT"
fi

say "Built helper for DPD2329 / DPD2350E_A_17.3.5.9.W10 / 6.1.172 only."
say "Compare SHA-256 with tools/wacom-dpd2329; use only when SELinux is Enforcing and kernelsu is not loaded."
