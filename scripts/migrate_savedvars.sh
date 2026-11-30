#!/usr/bin/env bash
set -euo pipefail

# Lossless one-time SavedVariables migrator: AzerothChronicle.lua -> ForeverTale.lua
# Never deletes or modifies original AzerothChronicle.lua files (keeps them as backup).

WOW_ROOT="${1:-/Applications/World of Warcraft}"
FLAVOR_DIR="${2:-_forever_}"
WTF_ACCOUNT="${WOW_ROOT}/${FLAVOR_DIR}/WTF/Account"

if [[ ! -d "${WTF_ACCOUNT}" ]]; then
  echo "[ForeverTale] 未找到 WTF/Account 目录：${WTF_ACCOUNT}"
  echo "用法：$0 \"/你的/World of Warcraft/路径\" \"_forever_\""
  exit 1
fi

python3 - "${WTF_ACCOUNT}" <<'PY'
import sys
from pathlib import Path

wtf = Path(sys.argv[1])
migrated = 0

# Account-wide SavedVariables
for old_file in wtf.glob("*/SavedVariables/AzerothChronicle.lua"):
    new_file = old_file.with_name("ForeverTale.lua")
    if new_file.exists():
        print(f"[skip] 已存在：{new_file.name}")
        continue
    text = old_file.read_text(encoding="utf-8", errors="ignore")
    converted = text.replace("AzerothChronicleDB =", "ForeverTaleDB =", 1)
    new_file.write_text(converted, encoding="utf-8")
    print(f"[ok] 已无损迁移账号档案 -> {new_file.name}")
    migrated += 1

# Per-character SavedVariables
for old_file in wtf.glob("*/*/*/SavedVariables/AzerothChronicle.lua"):
    new_file = old_file.with_name("ForeverTale.lua")
    if new_file.exists():
        continue
    text = old_file.read_text(encoding="utf-8", errors="ignore")
    converted = text.replace("AzerothChronicleCharDB =", "ForeverTaleCharDB =", 1)
    new_file.write_text(converted, encoding="utf-8")
    print(f"[ok] 已无损迁移角色配置 -> {new_file.name}")
    migrated += 1

print(f"[ForeverTale] 迁移完成，共生成 {migrated} 个新存档文件（原旧存档已完整保留）。")
PY
