#!/usr/bin/env bash
#
# Compile the statistics module against the macOS SDK.
#
# Axis/Stats/ imports Foundation and nothing else by design, so this is a full
# compile of the module rather than a partial one.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
echo "Compiling the Stats module…"
swiftc -c -O -wmo -module-name AxisStatsCheck -o "$WORK/stats.o" Axis/Stats/*.swift
echo "OK — $(ls Axis/Stats/*.swift | wc -l | tr -d ' ') files."
