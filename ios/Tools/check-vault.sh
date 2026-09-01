#!/usr/bin/env bash
#
# Compile the vault, its archive, and the models they serialise, without Xcode.
#
# The vault is the one place in this app where a mistake is unrecoverable: it
# holds multi-year history and there is no server copy. That makes it worth
# checking on every machine rather than only on one with Xcode.
#
# UIKit is stripped and Tools/UIShim.swift supplies the few symbols involved,
# the same arrangement check-skin-ui.sh uses.
set -euo pipefail

cd "$(dirname "$0")/.."

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# The real Face and Body model files transitively import UIKit and ARKit and
# reach the body capture stack, so they are shimmed rather than compiled — see
# Tools/VaultShim.swift for exactly what that does and does not cover. The
# vault's own code is compiled for real, which is the point.
SOURCES=(
  Axis/Judge/VisualJudge.swift
  Axis/Vault/Json.swift
  Axis/Vault/AccountStore.swift
  Axis/Vault/VaultArchive.swift
  Axis/Vault/VaultSnapshot.swift
  Axis/Record/MeasurementStore.swift
  Axis/Presentation/*.swift
  Axis/Control/*.swift
  Axis/Repeatability/*.swift
  Axis/Bilateral/*.swift
  Axis/Questions/*.swift
  Axis/Measurand/*.swift
  Axis/Stats/*.swift
  Axis/Quality/*.swift
  Tools/VaultShim.swift
)

# The whole Skin module except its UIKit-bearing files, the same split
# verify-skin.sh uses. The vault serialises SkinProfile, SkinCorrection and
# SkinPreferences, and those pull in most of the module's types.
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done


EXISTING=()
for file in "${SOURCES[@]}"; do
  [ -f "$file" ] && EXISTING+=("$file")
done

echo "Compiling ${#EXISTING[@]} vault files…"
swiftc -c -wmo -module-name AxisVaultCheck -o "$WORK/vault.o" "${EXISTING[@]}"
echo "OK — the vault and its archive compile."
