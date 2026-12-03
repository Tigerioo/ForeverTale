#!/usr/bin/env bash
set -euo pipefail

# Sync shared Media textures and Charts.lua from addon/shared/ into target addon folder(s).
# Avoids symlinks (Windows-safe) and '..' paths in WoW .toc files.
# Usage: ./scripts/sync_shared.sh [retail|forever|all]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SHARED_DIR="${PROJECT_ROOT}/addon/shared"
TARGET="${1:-retail}"

sync_target() {
  local addon_dir="$1"
  local dest="${PROJECT_ROOT}/addon/${addon_dir}"
  if [[ ! -d "${dest}" ]]; then
    echo "[sync_shared] Target directory not found: ${dest}" >&2
    exit 1
  fi
  mkdir -p "${dest}/Media"
  cp "${SHARED_DIR}/Media/"*.tga "${dest}/Media/"
  if [[ "${addon_dir}" == "ForeverTale-Retail" ]]; then
    mkdir -p "${dest}/UI/Widgets"
    cp "${SHARED_DIR}/Charts.lua" "${dest}/UI/Widgets/Charts.lua"
    echo "[sync_shared] Synced Media/*.tga + UI/Widgets/Charts.lua -> addon/${addon_dir}/"
  else
    cp "${SHARED_DIR}/Charts.lua" "${dest}/Charts.lua"
    echo "[sync_shared] Synced Media/*.tga + Charts.lua -> addon/${addon_dir}/"
  fi
}

case "${TARGET}" in
  retail)
    sync_target "ForeverTale-Retail"
    ;;
  forever)
    sync_target "ForeverTale"
    ;;
  all)
    sync_target "ForeverTale"
    sync_target "ForeverTale-Retail"
    ;;
  *)
    echo "Usage: $0 [retail|forever|all]" >&2
    exit 1
    ;;
esac
