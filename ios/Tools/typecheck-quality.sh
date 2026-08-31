#!/usr/bin/env bash
#
# Compile the capture-quality gate against the macOS SDK.
#
# Every file in Axis/Quality/ is arithmetic on a byte buffer by design — the
# same split that makes Axis/Skin/ checkable without Xcode. If a file here ever
# needs UIKit, it belongs in Axis/UI/ instead, and this script failing is the
# signal that the boundary has been crossed.
set -euo pipefail

cd "$(dirname "$0")/.."

SOURCES=(Axis/Skin/SkinRaster.swift Axis/Skin/SkinColor.swift Axis/Quality/*.swift)

echo "Compiling the Quality module…"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
# A real compile, not `-typecheck`: definite initialisation is a SIL
# diagnostic, so `-typecheck` passes code that will not build.
swiftc -c -O -wmo -module-name AxisQualityCheck -o "$WORK/quality.o" "${SOURCES[@]}"
echo "OK — $(ls Axis/Quality/*.swift | wc -l | tr -d ' ') files."
