#!/usr/bin/env bash
set -euo pipefail

# Multi-flavor release packager for unified brand ForeverTale (CurseForge Project ID: 1844755)
#   ./scripts/build_release.sh            -> builds Classic/Infinite (ForeverTale-<ver>.zip)
#   ./scripts/build_release.sh forever    -> builds dist/ForeverTale-<ver>.zip
#   ./scripts/build_release.sh retail     -> syncs shared assets & builds dist/ForeverTale-Retail-<ver>.zip
#                                            (archive root inside zip is strictly ForeverTale/ for CurseForge!)
#   ./scripts/build_release.sh all        -> builds both separate release archives

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_DIR="${PROJECT_ROOT}/addon"
OUT_DIR="${PROJECT_ROOT}/dist"
TARGET="${1:-forever}"

mkdir -p "${OUT_DIR}"

package_classic() {
  local src="${ADDON_DIR}/ForeverTale"
  local toc_file="${src}/ForeverTale.toc"
  if [[ ! -f "${toc_file}" ]]; then
    echo "[build_release] Missing TOC file: ${toc_file}" >&2
    exit 1
  fi
  local version
  version="$(awk '/^## Version:/ {print $3}' "${toc_file}" | tr -d '\r')"
  local zip_path="${OUT_DIR}/ForeverTale-${version}.zip"
  rm -f "${zip_path}"
  (
    cd "${ADDON_DIR}"
    zip -r -X "${zip_path}" "ForeverTale" \
      -x "*.DS_Store" -x "__MACOSX/*" -x "*.swp"
  )
  echo "[ForeverTale Classic/Infinite] Packaged release archive: ${zip_path}"
  ls -lh "${zip_path}"
}

package_retail() {
  local src="${ADDON_DIR}/ForeverTale-Retail"
  local toc_file="${src}/ForeverTale.toc"
  if [[ ! -f "${toc_file}" ]]; then
    echo "[build_release] Missing Retail TOC file: ${toc_file}" >&2
    exit 1
  fi
  local version
  version="$(awk '/^## Version:/ {print $3}' "${toc_file}" | tr -d '\r')"
  local zip_path="${OUT_DIR}/ForeverTale-Retail-${version}.zip"
  rm -f "${zip_path}"

  local stage_dir
  stage_dir="$(mktemp -d)"
  trap 'rm -rf "${stage_dir}"' RETURN
  mkdir -p "${stage_dir}/ForeverTale"
  cp -R "${src}/." "${stage_dir}/ForeverTale/"
  (
    cd "${stage_dir}"
    zip -r -X "${zip_path}" "ForeverTale" \
      -x "*.DS_Store" -x "__MACOSX/*" -x "*.swp"
  )
  echo "[ForeverTale Retail] Packaged CurseForge-ready release archive: ${zip_path}"
  ls -lh "${zip_path}"
}

case "${TARGET}" in
  forever)
    package_classic
    ;;
  retail)
    "${SCRIPT_DIR}/sync_shared.sh" retail
    package_retail
    ;;
  all)
    "${SCRIPT_DIR}/sync_shared.sh" all
    package_classic
    package_retail
    ;;
  *)
    echo "Usage: $0 [forever|retail|all]" >&2
    exit 1
    ;;
esac
