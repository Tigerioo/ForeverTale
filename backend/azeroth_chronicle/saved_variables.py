"""Shared validation and chronology for the game journal and its SQLite mirror."""

from __future__ import annotations

import re
from collections import Counter
from collections.abc import Iterable
from typing import Any

from .lua_parser import LuaParseError, parse_saved_variables

CURRENT_SCHEMA = 8
# Last representable UTC second. An old merger wrote 10**12 when neither
# device knew an item's acquisition time. This must never win a freshness check.
MAX_UNIX_SECONDS = 253402300799
_NOTE_KEY = re.compile(r"[0-9]+:[0-9]+")


def note_key(row: dict[str, Any]) -> str | None:
    """The game may reassign a colliding display ID, but never its original edit key."""
    if (row.get("type") or row.get("ty")) != "custom_note":
        return None
    ts = int(row.get("occurredAt") or row.get("recordedAt") or row.get("t") or 0)
    key = row.get("noteKey")
    if key is not None:
        if not isinstance(key, str) or not _NOTE_KEY.fullmatch(key) or not key.startswith(f"{ts}:"):
            raise LuaParseError("随笔的标识与创建时间不一致")
        return key
    ident = int(row.get("id") or 0)
    return f"{ts}:{ident}" if ident > 0 and ts > 0 else None


def identify_legacy_notes(rows: list[dict[str, Any]], next_event_id: int = 1) -> list[dict[str, Any]]:
    """Mirror the client's migration, assigning missing IDs in original array order."""
    legacy = {}
    next_id = max(1, int(next_event_id or 1))
    for index, row in enumerate(rows):
        if (row.get("type") or row.get("ty")) != "custom_note":
            continue
        ident = int(row.get("id") or 0)
        if ident > 0:
            next_id = max(next_id, ident + 1)
        else:
            legacy[index] = int(row.get("occurredAt") or row.get("recordedAt") or row.get("t") or 0)
    counts = Counter(legacy.values())
    result = list(rows)
    for index, ts in legacy.items():
        result[index] = {**rows[index], "id": next_id}
        next_id += 1
        if ts > 0 and counts[ts] == 1:
            result[index].setdefault("noteKey", f"{ts}:0")
    return result


def _rows(value: Any) -> Iterable[Any]:
    if isinstance(value, dict):
        return value.values()
    return value if isinstance(value, list) else ()


def parse_journal(raw: bytes, *, for_merge: bool = False) -> tuple[str, dict[str, Any]]:
    """Decode a whole file before publishing anything. Never guess between two roots."""
    values = parse_saved_variables(raw.decode("utf-8-sig"))
    roots = [key for key in ("ForeverTaleDB", "AzerothChronicleDB") if key in values]
    if len(roots) != 1 or (for_merge and len(values) != 1):
        raise LuaParseError("需要唯一的 ForeverTaleDB 或 AzerothChronicleDB 账号存档")
    root = values[roots[0]]
    if not isinstance(root, dict) or not isinstance(root.get("characters"), dict):
        raise LuaParseError("存档缺少有效的 characters 角色表")
    version = root.get("schemaVersion", 0)
    if type(version) is not int or version < 0 or version > CURRENT_SCHEMA:
        raise LuaParseError("存档格式版本无效或超出支持范围，请先更新伴侣工具")
    if not root["characters"]:
        raise LuaParseError("角色表为空，请检查是否选中了正确的账号存档")
    if "settings" in root and not isinstance(root["settings"], dict):
        raise LuaParseError("存档设置表格式无效")
    if "addonVersion" in root and not isinstance(root["addonVersion"], str):
        raise LuaParseError("插件版本无效")
    for guid, char in root["characters"].items():
        if not isinstance(guid, str) or not guid.strip() or not isinstance(char, dict) or not char:
            raise LuaParseError("存档包含无效的角色记录")
        for key in ("meta", "summary", "serverProfile", "pvpData", "combatStats", "deletedNotes"):
            if key in char and not isinstance(char[key], dict):
                raise LuaParseError(f"角色的 {key} 字段不是数据表")
        if char.get("meta", {}).get("charGuid", guid) != guid:
            raise LuaParseError("角色表键与 meta.charGuid 不匹配")
        stats = char.get("serverProfile", {}).get("statSync", {})
        if not isinstance(stats, dict):
            raise LuaParseError("角色统计来源格式无效")
        for key in ("sessions", "levelHistory", "goldLedger", "zoneSessions", "flightRecords",
                    "questEvents", "deathRecords", "milestones", "gearHistory", "legacyUnlocks"):
            stream = char.get(key, {})
            if not isinstance(stream, (dict, list)) or any(not isinstance(r, dict) for r in _rows(stream)):
                raise LuaParseError(f"角色的 {key} 存在无效记录")
        for row in _rows(char.get("goldLedger")):
            if not any(type(row.get(k)) in (int, float) for k in ("d", "delta", "deltaCopper")):
                raise LuaParseError("金币流水缺少有效的变动金额")
        for row in _rows(char.get("zoneSessions")):
            if not any(type(row.get(k)) in (int, float) and row[k] >= 0
                       for k in ("s", "sec", "activeSeconds", "activeSec")):
                raise LuaParseError("区域记录缺少有效的停留时长")
        for key, deleted_at in char.get("deletedNotes", {}).items():
            if (not isinstance(key, str) or not _NOTE_KEY.fullmatch(key)
                    or type(deleted_at) is not int or deleted_at <= 0):
                raise LuaParseError("随笔删除记录无效")
        for row in _rows(char.get("milestones")):
            if note_key(row) and (type(row.get("editedAt", 0)) is not int or row.get("editedAt", 0) < 0):
                raise LuaParseError("随笔编辑时间无效")
        for source in (char, char.get("summary", {})):
            for key in ("rolledUpGold", "zoneTimeTotals"):
                if key in source and not isinstance(source[key], dict):
                    raise LuaParseError(f"角色的 {key} 汇总数据无效")
    return roots[0], root


def latest_char_timestamp(char: dict[str, Any]) -> int:
    """Newest recorded event in this character's data, never the file's modification time."""
    latest = 0

    def observe(row: Any, *keys: str) -> None:
        nonlocal latest
        if isinstance(row, dict):
            for key in keys:
                value = row.get(key)
                if type(value) in (int, float) and latest < value <= MAX_UNIX_SECONDS:
                    latest = int(value)

    summary = char.get("summary", {})
    observe(char.get("meta"), "createdAt")
    observe(summary, "lastLogoutAt", "restedSavedAt", "moneyVerifiedAt", "playedVerifiedAt", "highestGoldAt")
    observe((char.get("serverProfile") or {}).get("statSync"), "attemptedAt", "updatedAt")
    for name in ("charSheet", "serverProfile", "armorySnapshot"):
        observe(char.get(name), "updatedAt")
    for name, keys in (
        ("sessions", ("loginAt", "logoutAt")),
        ("levelHistory", ("reachedAt",)),
        ("goldLedger", ("recordedAt", "t", "ts")),
        ("milestones", ("occurredAt", "recordedAt", "t", "editedAt")),
        ("zoneSessions", ("enteredAt", "leftAt", "a", "b", "t", "lt")),
        ("questEvents", ("turnedInAt", "t")),
        ("deathRecords", ("diedAt", "t", "rivalUpdatedAt")),
        ("flightRecords", ("startedAt", "landedAt", "s", "e")),
        ("gearCatalog", ("firstSeenAt", "lastSeenAt", "fs", "ls")),
        ("recentLootOrigins", ("at",)),
        ("legacyUnlocks", ("unlockedAt",)),
        ("gearHistory", ("occurredAt", "equippedAt")),
    ):
        for row in _rows(char.get(name)):
            observe(row, *keys)
    for row in _rows(char.get("levelSnapshots")):
        if isinstance(row, dict) and row.get("source") != "backfill":
            observe(row, "ts")
    for key in ("kills", "matches", "duels"):
        for row in _rows((char.get("pvpData") or {}).get(key)):
            observe(row, "ts")
    for source in (char, summary):
        rolled = source.get("rolledUpGold")
        if isinstance(rolled, dict):
            observe(rolled, "updatedAt", "lastRolledAt", "cutoffTs")
            observe(rolled.get("topIncome"), "t", "recordedAt")
            for row in _rows(rolled.get("topExpenses")):
                observe(row, "t", "recordedAt")
    deletions = (char.get("deletedNotes") or {}).values()
    return max(latest, max((ts for ts in deletions if ts <= MAX_UNIX_SECONDS), default=0))
