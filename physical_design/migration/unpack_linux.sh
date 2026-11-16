#!/bin/bash
set -euo pipefail
PACKAGE_DIR=$(cd "$(dirname "$0")" && pwd)
TARGET_DIR=${1:-$HOME/beidou_local_20261116}
mkdir -p "$TARGET_DIR"
TARGET_DIR=$(cd "$TARGET_DIR" && pwd)
fs_type=$(stat -f -c %T "$TARGET_DIR")
case "$fs_type" in *hgfs*|*ntfs*|fuseblk|9p) echo 'Choose a native Linux filesystem: Milkyway filenames contain colons.' >&2;exit 2;;esac
test ! -e "$TARGET_DIR/checkpoint/work.mw" || { echo 'Checkpoint already exists; choose a fresh target directory.' >&2;exit 2; }
(cd "$PACKAGE_DIR/archives" && sha256sum -c SHA256SUMS)
mkdir -p "$TARGET_DIR/pdk" "$TARGET_DIR/checkpoint"
tar -xzf "$PACKAGE_DIR/archives/tsmc28_pdk_full.tar.gz" -C "$TARGET_DIR/pdk"
tar -xzf "$PACKAGE_DIR/archives/icc_floorplan_checkpoint.tar.gz" -C "$TARGET_DIR/checkpoint"
tar -xzf "$PACKAGE_DIR/archives/project_source.tar.gz" -C "$TARGET_DIR"
gzip -dc "$TARGET_DIR/project/logic_synth/output/final.v.gz" >"$TARGET_DIR/project/logic_synth/output/final.v"
echo 'a7d8b9f3451bbef886812b9ffa41a5ad1209f85c2a32753c7ea3f172279e3906  project/logic_synth/output/final.v' | (cd "$TARGET_DIR" && sha256sum -c -)
printf '%s\n' "$TARGET_DIR" >"$PACKAGE_DIR/installed_path.txt"
echo "UNPACK_COMPLETE $TARGET_DIR"
