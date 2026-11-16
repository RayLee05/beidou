#!/bin/bash
set -u
echo '=== Resources ==='
hostname;getconf _NPROCESSORS_ONLN;free -m;df -h "$HOME"
echo '=== EDA commands (availability is not a license check) ==='
for tool in icc_shell dc_shell vcs lc_shell innovus StarXtract calibre;do command -v "$tool" || true;done
