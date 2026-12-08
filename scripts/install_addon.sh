#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ADDON_ROOT="${PROJECT_ROOT}/addon"

WOW_ROOT="${1:-/Applications/World of Warcraft}"
FLAVOR_DIR="${2:-_forever_}"
TARGET_PARENT="${WOW_ROOT}/${FLAVOR_DIR}/Interface/AddOns"

if [[ ! -d "${WOW_ROOT}/${FLAVOR_DIR}" ]]; then
  echo "[ForeverTale] 未找到目录：${WOW_ROOT}/${FLAVOR_DIR}"
  echo "用法：$0 \"/你的/World of Warcraft/路径\" \"_forever_\""
  exit 1
fi

mkdir -p "${TARGET_PARENT}"

MODULES=(
  "ForeverTale:核心静默内核"
  "ForeverTale_UI:主界面与可视化视图（按需加载）"
  "ForeverTale_LocaleEN:英文语言包（按需加载）"
  "ForeverTale_Pets:猎人宠物图谱（猎人专属按需加载）"
)

echo "[ForeverTale] 已创建软链接："
for entry in "${MODULES[@]}"; do
  name="${entry%%:*}"
  desc="${entry#*:}"
  src="${ADDON_ROOT}/${name}"
  dst="${TARGET_PARENT}/${name}"
  if [[ -d "${src}" ]]; then
    if [[ -L "${dst}" || -d "${dst}" ]]; then
      rm -rf "${dst}"
    fi
    ln -s "${src}" "${dst}"
    echo "  ${dst} -> ${src} (${desc})"
  fi
done

echo "进入魔兽世界无限服后，在插件列表勾选「ForeverTale」及其按需子模块（主界面 / 英文语言包 / 猎人宠物图谱）即可生效！"
echo "提示：如曾使用旧版 AzerothChronicle，可运行 scripts/migrate_savedvars.sh 无损迁移历史记录。"
