#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_SRC="${PROJECT_ROOT}/addon/AzerothChronicle"

WOW_ROOT="${1:-/Applications/World of Warcraft}"
FLAVOR_DIR="${2:-_forever_}"
TARGET_PARENT="${WOW_ROOT}/${FLAVOR_DIR}/Interface/AddOns"
TARGET_LINK="${TARGET_PARENT}/AzerothChronicle"

if [[ ! -d "${WOW_ROOT}/${FLAVOR_DIR}" ]]; then
  echo "[AzerothChronicle] 未找到目录：${WOW_ROOT}/${FLAVOR_DIR}"
  echo "用法：$0 \"/你的/World of Warcraft/路径\" \"_forever_\""
  exit 1
fi

mkdir -p "${TARGET_PARENT}"

if [[ -L "${TARGET_LINK}" || -d "${TARGET_LINK}" ]]; then
  rm -rf "${TARGET_LINK}"
fi

ln -s "${ADDON_SRC}" "${TARGET_LINK}"
echo "[AzerothChronicle] 已创建软链接："
echo "  ${TARGET_LINK} -> ${ADDON_SRC}"
echo "进入魔兽世界无限服后，在角色选择界面勾选「艾泽拉斯行纪 (Azeroth Chronicle)」即可生效！"
