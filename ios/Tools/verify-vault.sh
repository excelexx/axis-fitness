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
  Tools/VaultShim.swift
  Tools/VerifyVault.swift
)
for file in Axis/Skin/*.swift; do
  case "$file" in
    *"+Image.swift"|*"SkinStore.swift") continue ;;
  esac
  SOURCES+=("$file")
done

# SkinAnalysis attaches a QualityReport to every reading.
SOURCES+=(Axis/Quality/*.swift Axis/Stats/*.swift Axis/Repeatability/*.swift)
swiftc -O -o "$BIN" "${SOURCES[@]}"
"$BIN"
