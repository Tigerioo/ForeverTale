#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_DIR="${PROJECT_ROOT}/addon"
TOC_FILE="${ADDON_DIR}/ForeverTale/ForeverTale.toc"

VERSION="$(awk '/^## Version:/ {print $3}' "${TOC_FILE}" | tr -d '\r')"
OUT_DIR="${PROJECT_ROOT}/dist"
ZIP_NAME="ForeverTale-${VERSION}.zip"
ZIP_PATH="${OUT_DIR}/${ZIP_NAME}"

mkdir -p "${OUT_DIR}"
rm -f "${ZIP_PATH}"

(
  cd "${ADDON_DIR}"
  zip -r -X "${ZIP_PATH}" ForeverTale ForeverTale_UI ForeverTale_LocaleEN ForeverTale_Pets \
    -x "*.DS_Store" -x "__MACOSX/*" -x "*.swp"
)

echo "[ForeverTale] Packaged release archive: ${ZIP_PATH}"
ls -lh "${ZIP_PATH}"
