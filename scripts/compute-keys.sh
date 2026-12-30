#!/usr/bin/env bash
set -euo pipefail

# Compute a content-addressed toolchain cache key for the OpenWrt/ZWRT source.
# Host-built on Ubuntu 24.04 x86_64 runners; no Docker env hash needed.
#
# Usage:
#   compute-keys.sh <src_dir> <config_file>
#
# Writes KEY=VALUE lines to stdout (and to $GITHUB_OUTPUT when present).

SRC_DIR="${1:?Usage: compute-keys.sh <src_dir> <config_file>}"
CONFIG_FILE="${2:?Usage: compute-keys.sh <src_dir> <config_file>}"

if [ ! -d "$SRC_DIR/.git" ]; then
  echo "ERROR: $SRC_DIR is not a git repository" >&2
  exit 1
fi

git_obj_hash() {
  git -C "$SRC_DIR" rev-parse "HEAD:${1}" 2>/dev/null || echo "missing"
}

KERNEL_PATCHVER="$(
  sed -n 's/^KERNEL_PATCHVER[[:space:]]*:=[[:space:]]*//p' "$SRC_DIR/target/linux/zte/Makefile" 2>/dev/null \
    | head -n1 | tr -d '[:space:]'
)"
KERNEL_PATCHVER="${KERNEL_PATCHVER:-7.3}"

KERNEL_REL_PATH=""
for candidate in \
  "target/linux/generic/kernel-${KERNEL_PATCHVER}" \
  "include/kernel-${KERNEL_PATCHVER}"; do
  if [ -f "$SRC_DIR/$candidate" ]; then
    KERNEL_REL_PATH="$candidate"
    break
  fi
done
if [ -z "$KERNEL_REL_PATH" ]; then
  echo "ERROR: Could not locate kernel-${KERNEL_PATCHVER} metadata file" >&2
  exit 1
fi

TOOLS_TREE="$(git_obj_hash tools)"
TOOLCHAIN_TREE="$(git_obj_hash toolchain)"
KERNEL_BLOB="$(git_obj_hash "$KERNEL_REL_PATH")"
KVER_MK_BLOB="$(git_obj_hash include/kernel-version.mk)"
TC_BUILD_MK_BLOB="$(git_obj_hash include/toolchain-build.mk)"
HOST_BUILD_MK_BLOB="$(git_obj_hash include/host-build.mk)"
RULES_MK_BLOB="$(git_obj_hash rules.mk)"
CONFIG_BUILD_IN_BLOB="$(git_obj_hash config/Config-build.in)"
ZTE_TARGET_MK_BLOB="$(git_obj_hash target/linux/zte/Makefile)"
ZX279133_TARGET_MK_BLOB="$(git_obj_hash target/linux/zte/zx279133/target.mk)"

# Host-tools / toolchain-affecting config flags (SDK / IB do not affect them).
TOOLS_FLAGS_HASH="$(
  grep -hE '^CONFIG_(DEVEL|CCACHE|SDK|USE_MOLD|BPF_TOOLCHAIN|BUILD_ALL_HOST_TOOLS|TARGET_INITRAMFS_COMPRESSION|GCC_|MUSL|GLIBC)' "$CONFIG_FILE" 2>/dev/null \
    | sort -u | sha256sum | cut -c1-12 || true
)"

TOOLCHAIN_HASH="$(
  printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\nhost-ubuntu2404-x86_64\n' \
    "$TOOLS_TREE" \
    "$TOOLCHAIN_TREE" \
    "$KERNEL_PATCHVER" \
    "$KERNEL_BLOB" \
    "$KVER_MK_BLOB" \
    "$TC_BUILD_MK_BLOB" \
    "$HOST_BUILD_MK_BLOB" \
    "$RULES_MK_BLOB" \
    "$CONFIG_BUILD_IN_BLOB" \
    "$ZTE_TARGET_MK_BLOB" \
    "$ZX279133_TARGET_MK_BLOB" \
    "$TOOLS_FLAGS_HASH" \
    | sha256sum | cut -c1-16
)"
TOOLCHAIN_KEY="tc-ubuntu2404-x86_64-${TOOLCHAIN_HASH}"
CONFIG_HASH="$(sha256sum "$CONFIG_FILE" | cut -c1-16)"

echo "kernel_patchver=${KERNEL_PATCHVER}"
echo "toolchain_key=${TOOLCHAIN_KEY}"
echo "config_hash=${CONFIG_HASH}"

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "kernel_patchver=${KERNEL_PATCHVER}"
    echo "toolchain_key=${TOOLCHAIN_KEY}"
    echo "config_hash=${CONFIG_HASH}"
  } >> "$GITHUB_OUTPUT"
fi
