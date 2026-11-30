#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_SRC="${PROJECT_ROOT}/addon/ForeverTale"

WOW_ROOT="${1:-/Applications/World of Warcraft}"
FLAVOR_DIR="${2:-_forever_}"
TARGET_PARENT="${WOW_ROOT}/${FLAVOR_DIR}/Interface/AddOns"
TARGET_LINK="${TARGET_PARENT}/ForeverTale"

if [[ ! -d "${WOW_ROOT}/${FLAVOR_DIR}" ]]; then
  echo "[ForeverTale] 未找到目录：${WOW_ROOT}/${FLAVOR_DIR}"
  echo "用法：$0 \"/你的/World of Warcraft/路径\" \"_forever_\""
  exit 1
fi

mkdir -p "${TARGET_PARENT}"

if [[ -L "${TARGET_LINK}" || -d "${TARGET_LINK}" ]]; then
  rm -rf "${TARGET_LINK}"
fi

ln -s "${ADDON_SRC}" "${TARGET_LINK}"
echo "[ForeverTale] 已创建软链接："
echo "  ${TARGET_LINK} -> ${ADDON_SRC}"
echo "进入魔兽世界无限服后，在插件列表勾选「无限物语 · 艾泽拉斯旅行日志 (ForeverTale)」即可生效！"
echo "提示：如曾使用旧版 AzerothChronicle，可运行 scripts/migrate_savedvars.sh 无损迁移历史记录。"
