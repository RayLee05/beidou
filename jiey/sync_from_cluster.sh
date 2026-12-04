#!/usr/bin/env bash
# Mirror jiey util80 sign-off data from BUPT cluster into ./jiey/
set -eo pipefail

REMOTE="${REMOTE:-vnc.buptic.top}"
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC_UTIL80="/temp2/proj/yj/beidou/post/experiments/util80_20261127"
SRC_FINAL="/temp2/proj/yj/beidou/post/final"

MODE="${1:-all}"
mkdir -p "$ROOT/metadata" "$ROOT/figures" "$ROOT/sta/ss" "$ROOT/sta/ff" "$ROOT/gls" "$ROOT/gds" "$ROOT/large"

sync_small() {
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/summary.json" "$ROOT/sta/summary.json"
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/最终静态时序报告.md" "$ROOT/sta/"
  scp "${REMOTE}:${SRC_FINAL}/reports/gls/validated_summary.json" "$ROOT/gls/" 2>/dev/null || true
  mkdir -p "$ROOT/gls/logs"
  for f in compile.log sdf.log sim.log input_integrity.log; do
    scp "${REMOTE}:${SRC_FINAL}/reports/gls/${f}" "$ROOT/gls/logs/" 2>/dev/null || true
  done
  mkdir -p "$ROOT/sta/logs"
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/input_integrity.log" "$ROOT/sta/logs/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/reports/gds/independent_reader.json" "$ROOT/gds/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_UTIL80}/delivery/最终结果汇总.md" "$ROOT/metadata/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/final_summary.json" "$ROOT/metadata/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/manifest.json" "$ROOT/metadata/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/figures/"*.png "$ROOT/figures/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ss/violations.rpt" "$ROOT/sta/ss/"
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ss/check.rpt" "$ROOT/sta/ss/"
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ff/violations.rpt" "$ROOT/sta/ff/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ff/check.rpt" "$ROOT/sta/ff/" 2>/dev/null || true
  ssh "$REMOTE" "head -22 ${SRC_FINAL}/reports/sta/ss/coverage.rpt" > "$ROOT/sta/ss/coverage_header.rpt"
  ssh "$REMOTE" "head -22 ${SRC_FINAL}/reports/sta/ff/coverage.rpt" > "$ROOT/sta/ff/coverage_header.rpt"
  echo "Small files synced to $ROOT"
}

sync_large() {
  mkdir -p "$ROOT/large/results" "$ROOT/large/sta"
  scp "${REMOTE}:${SRC_UTIL80}/results/bds_bb_6ch_pad_top.gds" "$ROOT/large/results/"
  scp "${REMOTE}:${SRC_UTIL80}/results/postroute.v" "$ROOT/large/results/"
  scp "${REMOTE}:${SRC_UTIL80}/results/postroute.sdc" "$ROOT/large/results/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_UTIL80}/results/postroute.max" "$ROOT/large/results/"
  scp "${REMOTE}:${SRC_UTIL80}/results/postroute.min" "$ROOT/large/results/" 2>/dev/null || true
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ss/coverage.rpt" "$ROOT/large/sta/ss_coverage.rpt"
  scp "${REMOTE}:${SRC_FINAL}/reports/sta/ff/coverage.rpt" "$ROOT/large/sta/ff_coverage.rpt"
  echo "Large files under $ROOT/large/ ($(du -sh "$ROOT/large" | cut -f1))"
}

case "$MODE" in
  --meta-only) sync_small ;;
  --large-only) sync_large ;;
  all)
    sync_small
    sync_large
    ;;
  *)
    echo "Usage: $0 [all|--meta-only|--large-only]" >&2
    exit 2
    ;;
esac