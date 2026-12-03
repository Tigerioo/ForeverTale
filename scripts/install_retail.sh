#!/usr/bin/env bash
set -euo pipefail

# Install ForeverTale (WoW Retail 11.x / 12.x Midnight) via symlink for local testing.
# Creates _retail_/Interface/AddOns/ForeverTale -> addon/ForeverTale-Retail
# Usage: ./scripts/install_retail.sh ["/Applications/World of Warcraft"] ["_retail_"]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_SRC="${PROJECT_ROOT}/addon/ForeverTale-Retail"

WOW_ROOT="${1:-/Applications/World of Warcraft}"
FLAVOR_DIR="${2:-_retail_}"
TARGET_PARENT="${WOW_ROOT}/${FLAVOR_DIR}/Interface/AddOns"
TARGET_LINK="${TARGET_PARENT}/ForeverTale"
LEGACY_LINK="${TARGET_PARENT}/AzerothTale"

if [[ ! -d "${WOW_ROOT}/${FLAVOR_DIR}" ]]; then
  echo "[ForeverTale] 未找到目录：${WOW_ROOT}/${FLAVOR_DIR}"
  echo "用法：$0 \"/你的/World of Warcraft/路径\" \"_retail_\""
  exit 1
fi

"${SCRIPT_DIR}/sync_shared.sh" retail
mkdir -p "${TARGET_PARENT}"

# Clean up any legacy pre-rename AzerothTale symlink/folder if present
if [[ -L "${LEGACY_LINK}" ]]; then
  rm -f "${LEGACY_LINK}"
  echo "[ForeverTale] 已移除旧版软链接：${LEGACY_LINK}"
fi

if [[ -L "${TARGET_LINK}" || -d "${TARGET_LINK}" ]]; then
  rm -rf "${TARGET_LINK}"
fi

ln -s "${ADDON_SRC}" "${TARGET_LINK}"
echo "[ForeverTale] 已创建正式服软链接："
echo "  ${TARGET_LINK} -> ${ADDON_SRC}"
echo "进入魔兽世界正式服后，在插件列表勾选「ForeverTale · 艾泽拉斯永恒手账（正式服）」即可生效（输入 /ft 打开）！"
