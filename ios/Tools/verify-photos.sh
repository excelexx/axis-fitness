#!/usr/bin/env bash
#
# The whole face pipeline against real photographs. See
# Tools/VerifyAgainstPhotographs.swift.
#
# Not part of `make verify`: there are no photographs in this repository and
# there should not be. Run it against a directory of your own.
#
#   make photos PHOTOS=~/Pictures/faces
#
# Vision runs here and does not run in the iOS Simulator, so this is the only
# way to exercise the real detector short of a device.
set -euo pipefail

cd "$(dirname "$0")/.."

[ $# -ge 1 ] || { echo "usage: verify-photos.sh <directory-of-photographs>"; exit 2; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

SOURCES=(Tools/VerifyAgainstPhotographs.swift)
SOURCES+=(Axis/Bilateral/*.swift Axis/Quality/*.swift Axis/Stats/*.swift)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

swiftc -O -o "$WORK/verify-photos" "${SOURCES[@]}"
"$WORK/verify-photos" "$1"
