#!/usr/bin/env bash
#
# Runs the vault archive and snapshot behaviour checks against a real temporary
# directory. See Tools/VerifyVault.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
BIN=$(mktemp -d)/verify-vault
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
  Tools/VerifyVault.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift"|*"SkinAnalysisCoordinator.swift") continue ;;
  esac
  SOURCES+=("$file")
done

swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
