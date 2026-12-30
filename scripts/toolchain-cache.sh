#!/usr/bin/env bash
set -euo pipefail

# Pack/restore/touch the OpenWrt host tools + cross toolchain as a reusable cache.
# Cross-job portable: stages only relative paths under the source root.
#
# Usage:
#   toolchain-cache.sh pack    <src_dir> <out_tar_zst>
#   toolchain-cache.sh restore <src_dir> <in_tar_zst>
#   toolchain-cache.sh touch   <src_dir>

ACTION="${1:?Usage: toolchain-cache.sh <pack|restore|touch> <src_dir> [tarball]}"
SRC_DIR="${2:?Missing source dir}"
TARBALL="${3:-}"

resolve_stamps() {
  local tmp_mk
  tmp_mk="$(mktemp)"
  cat > "$tmp_mk" <<'EOF'
include Makefile
print-stamps:
	@echo "TOOLS_STAMP=$(tools/stamp-compile)"
	@echo "TC_STAMP=$(toolchain/stamp-compile)"
EOF
  make -C "$SRC_DIR" -r -s -f "$tmp_mk" OPENWRT_BUILD=1 print-stamps 2>/dev/null \
    | grep -E '^(TOOLS_STAMP|TC_STAMP)='
  rm -f "$tmp_mk"
}

case "$ACTION" in
  pack)
    : "${TARBALL:?Missing output tarball path}"
    TOOLS_STAMP=""
    TC_STAMP=""
    eval "$(resolve_stamps)"
    if [ -z "$TOOLS_STAMP" ] || [ -z "$TC_STAMP" ]; then
      echo "ERROR: Failed to resolve tools/toolchain stamp paths" >&2
      exit 1
    fi
    echo "Resolved TOOLS_STAMP=${TOOLS_STAMP}"
    echo "Resolved TC_STAMP=${TC_STAMP}"
    mkdir -p "$(dirname "$TOOLS_STAMP")" "$(dirname "$TC_STAMP")"
    touch "$TOOLS_STAMP" "$TC_STAMP"

    echo "=== Packing staging_dir/host and staging_dir/toolchain-* ==="
    tar -C "$SRC_DIR" -I 'zstd -T0 -9' -cf "$TARBALL" \
      staging_dir/host \
      staging_dir/toolchain-*
    ls -lh "$TARBALL"
    ;;

  restore)
    : "${TARBALL:?Missing input tarball path}"
    echo "=== Extract toolchain cache into $SRC_DIR ==="
    tar -C "$SRC_DIR" -I 'zstd -d -T0' -xf "$TARBALL"
    ;;

  touch)
    echo "=== Refresh staging_dir stamp timestamps ==="
    cd "$SRC_DIR"
    mkdir -p build_dir/host/stamp staging_dir/host/include/sys
    if [ -d tools/include ]; then
      cp -f tools/include/*.h staging_dir/host/include/ 2>/dev/null || true
      cp -f tools/include/sys/*.h staging_dir/host/include/sys/ 2>/dev/null || true
    fi
    touch staging_dir/host/.prepared
    find staging_dir/host/stamp -type f -exec touch {} +
    for tc_dir in staging_dir/toolchain-*; do
      [ -d "$tc_dir" ] || continue
      [ -f "$tc_dir/info.mk" ] && touch "$tc_dir/info.mk"
      [ -d "$tc_dir/stamp" ] && find "$tc_dir/stamp" -type f -exec touch {} +
    done
    sleep 1
    touch staging_dir/host/stamp/.tools_compile_*
    touch staging_dir/toolchain-*/stamp/.toolchain_compile

    TOOLS_STAMP=""
    TC_STAMP=""
    eval "$(resolve_stamps)"
    if [ -n "$TOOLS_STAMP" ] && [ -f "$TOOLS_STAMP" ] && [ -n "$TC_STAMP" ] && [ -f "$TC_STAMP" ]; then
      echo "[OK] Exact top-level stamps matched."
    else
      echo "[WARN] Stamp suffix differs; missing tools will compile incrementally."
    fi
    ;;

  *)
    echo "Unknown action: $ACTION" >&2
    exit 1
    ;;
esac
