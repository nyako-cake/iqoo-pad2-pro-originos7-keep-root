#!/system/bin/sh
#
# Build a KernelSU v3.3.2 bundled init_boot on-device from a STOCK image.
# Deliberately does not pass -m/-i, so ksud uses its built-in official assets
# and writes "bundled=1" into ksu_config. Also does not pass --no-install.
#
# Usage:
#   make-official-init-boot.sh <stock-init_boot.img> <official-ksud> [kmi] [outdir]
#
# Optional environment:
#   OUTNAME=init_boot_official_bundled.img
#   EXPECTED_OUTPUT_SHA=<sha256>   fail if the generated image differs
#

die() {
    echo "error: $*" >&2
    exit 1
}

STOCK=${1:-}
KSUD=${2:-}
KMI=${3:-android14-6.1}
OUTDIR=${4:-/data/local/tmp/ksu-official}
OUTNAME=${OUTNAME:-init_boot_official_bundled.img}
EXPECTED_OUTPUT_SHA=${EXPECTED_OUTPUT_SHA:-}

[ -n "$STOCK" ] || die "usage: $0 <stock-init_boot.img> <official-ksud> [kmi] [outdir]"
[ -n "$KSUD" ] || die "usage: $0 <stock-init_boot.img> <official-ksud> [kmi] [outdir]"
[ -f "$STOCK" ] || die "stock image not found: $STOCK"
[ -x "$KSUD" ] || [ -f "$KSUD" ] || die "ksud not found: $KSUD"
[ -x "$KSUD" ] || die "ksud is not executable: $KSUD"

VERSION=$("$KSUD" --version 2>&1 | head -n 1)
[ "$VERSION" = "ksud 3.3.2 (uapi: 7)" ] || die "refusing non-v3.3.2 ksud: $VERSION"

mkdir -p "$OUTDIR" || die "cannot create output directory: $OUTDIR"
OUTPUT="$OUTDIR/$OUTNAME"

[ ! -e "$OUTPUT" ] || die "output already exists; remove it or choose another OUTNAME: $OUTPUT"

STOCK_SHA=$(sha256sum "$STOCK" 2>/dev/null | awk '{print $1}')
KSUD_SHA=$(sha256sum "$KSUD" 2>/dev/null | awk '{print $1}')
[ -n "$STOCK_SHA" ] || die "cannot hash stock image"
[ -n "$KSUD_SHA" ] || die "cannot hash ksud"

echo "STOCK=$STOCK"
echo "STOCK_SHA=$STOCK_SHA"
echo "KSUD=$KSUD"
echo "KSUD_SHA=$KSUD_SHA"
echo "KMI=$KMI"
echo "OUTPUT=$OUTPUT"
echo "Using official bundled assets: no -m, no -i, no --no-install"

"$KSUD" boot-patch \
    -b "$STOCK" \
    --partition init_boot \
    --kmi "$KMI" \
    --allow-shell \
    --out-name "$OUTNAME" \
    -o "$OUTDIR"
RC=$?
[ "$RC" = "0" ] || die "ksud boot-patch exited with $RC"
[ -f "$OUTPUT" ] || die "ksud reported success but output is missing: $OUTPUT"

OUTPUT_SHA=$(sha256sum "$OUTPUT" 2>/dev/null | awk '{print $1}')
OUTPUT_BYTES=$(wc -c < "$OUTPUT" 2>/dev/null | tr -d '[:space:]')
echo "OUTPUT_SHA=$OUTPUT_SHA"
echo "OUTPUT_BYTES=$OUTPUT_BYTES"

if [ -n "$EXPECTED_OUTPUT_SHA" ]; then
    [ "$EXPECTED_OUTPUT_SHA" = "$OUTPUT_SHA" ] || die "generated image SHA-256 does not match EXPECTED_OUTPUT_SHA"
    echo "EXPECTED_OUTPUT_SHA_MATCH=1"
fi

echo "Inspect the image contents before flashing. Do not reuse this output for another build."
