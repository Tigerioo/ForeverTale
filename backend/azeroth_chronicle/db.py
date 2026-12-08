"""SQLite storage layer for ForeverTale (Azeroth Chronicle)."""

from __future__ import annotations

import json
import sqlite3
import zlib
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

DEFAULT_DB_PATH = Path.home() / ".azeroth-chronicle" / "chronicle.db"

SCHEMA_SQL = """
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS characters (
    char_guid TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    realm TEXT NOT NULL,
    faction TEXT DEFAULT '',
    race TEXT DEFAULT '',
    class_token TEXT DEFAULT '',
    class_name TEXT DEFAULT '',
    game_flavor TEXT DEFAULT 'forever',
    current_level INTEGER DEFAULT 1,
    total_played_sec INTEGER DEFAULT 0,
    level_played_sec INTEGER DEFAULT 0,
    last_money_copper INTEGER DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS sessions (
    session_id TEXT PRIMARY KEY,
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    login_at TEXT NOT NULL,
    logout_at TEXT NOT NULL,
    active_seconds INTEGER DEFAULT 0,
    afk_seconds INTEGER DEFAULT 0,
    xp_gained INTEGER DEFAULT 0,
    copper_delta INTEGER DEFAULT 0,
    start_level INTEGER DEFAULT 1,
    end_level INTEGER DEFAULT 1
);

CREATE TABLE IF NOT EXISTS level_history (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    level INTEGER NOT NULL,
    reached_at TEXT NOT NULL,
    level_played_sec INTEGER DEFAULT 0,
    total_played_sec INTEGER DEFAULT 0,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    subzone_name TEXT DEFAULT '',
    trigger_source TEXT DEFAULT '',
    screenshot_path TEXT DEFAULT '',
    PRIMARY KEY (char_guid, level)
);

CREATE TABLE IF NOT EXISTS zone_sessions (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    session_id TEXT DEFAULT '',
    level INTEGER DEFAULT 1,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT NOT NULL,
    subzone_name TEXT DEFAULT '',
    entered_at TEXT NOT NULL,
    left_at TEXT NOT NULL,
    active_seconds INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS quest_events (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    quest_id INTEGER NOT NULL,
    quest_title TEXT NOT NULL,
    level INTEGER DEFAULT 1,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    accepted_at TEXT NOT NULL,
    turned_in_at TEXT NOT NULL,
    xp_reward INTEGER DEFAULT 0,
    copper_reward INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS combat_stats (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    stat_date TEXT NOT NULL,
    level INTEGER NOT NULL,
    map_id INTEGER NOT NULL,
    npc_id INTEGER NOT NULL,
    npc_name TEXT NOT NULL,
    npc_rank TEXT NOT NULL DEFAULT 'normal',
    kill_count INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (char_guid, stat_date, level, map_id, npc_id, npc_name, npc_rank)
);

CREATE TABLE IF NOT EXISTS death_records (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    level INTEGER DEFAULT 1,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    subzone_name TEXT DEFAULT '',
    died_at TEXT NOT NULL,
    killer_name TEXT DEFAULT '',
    killing_spell TEXT DEFAULT '',
    damage_amount INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS gold_ledger (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    level INTEGER DEFAULT 1,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    recorded_at TEXT NOT NULL,
    delta_copper INTEGER NOT NULL,
    balance_copper INTEGER NOT NULL,
    category TEXT DEFAULT 'other',
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS milestones (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    level INTEGER DEFAULT 1,
    occurred_at TEXT NOT NULL,
    milestone_type TEXT NOT NULL,
    title TEXT NOT NULL,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    subzone_name TEXT DEFAULT '',
    detail_json TEXT DEFAULT '{}',
    screenshot_path TEXT DEFAULT '',
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS party_companions (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    companion_name TEXT NOT NULL,
    class_name TEXT DEFAULT '',
    together_seconds INTEGER DEFAULT 0,
    last_seen_at TEXT NOT NULL,
    PRIMARY KEY (char_guid, companion_name)
);

CREATE TABLE IF NOT EXISTS flight_records (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    level INTEGER DEFAULT 1,
    started_at TEXT NOT NULL,
    landed_at TEXT NOT NULL,
    duration_sec INTEGER DEFAULT 0,
    from_map_id INTEGER DEFAULT 0,
    from_zone TEXT NOT NULL DEFAULT '',
    from_subzone TEXT DEFAULT '',
    to_map_id INTEGER DEFAULT 0,
    to_zone TEXT NOT NULL DEFAULT '',
    to_subzone TEXT DEFAULT '',
    cost_copper INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS legacy_challenges (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    achievement_id INTEGER NOT NULL,
    cat_name TEXT DEFAULT '',
    name TEXT NOT NULL,
    completed INTEGER NOT NULL DEFAULT 0,
    cur_val INTEGER NOT NULL DEFAULT 0,
    max_val INTEGER NOT NULL DEFAULT 1,
    pct INTEGER NOT NULL DEFAULT 0,
    is_explore INTEGER NOT NULL DEFAULT 0,
    zone_key TEXT DEFAULT '',
    missing_json TEXT DEFAULT '[]',
    earned_date TEXT DEFAULT '',
    PRIMARY KEY (char_guid, achievement_id)
);

CREATE TABLE IF NOT EXISTS legacy_unlocks (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    achievement_id INTEGER NOT NULL,
    name TEXT NOT NULL,
    cat_name TEXT DEFAULT '',
    is_explore INTEGER NOT NULL DEFAULT 0,
    level INTEGER DEFAULT 1,
    map_id INTEGER DEFAULT 0,
    zone_name TEXT DEFAULT '',
    subzone_name TEXT DEFAULT '',
    zone_seconds_at_unlock INTEGER DEFAULT 0,
    unlocked_at TEXT NOT NULL,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS armory_categories (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    cat_id INTEGER NOT NULL,
    name TEXT NOT NULL,
    is_weapon INTEGER NOT NULL DEFAULT 0,
    collected INTEGER NOT NULL DEFAULT 0,
    total INTEGER NOT NULL DEFAULT 0,
    pct INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (char_guid, cat_id)
);

CREATE TABLE IF NOT EXISTS gear_catalog (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    item_id INTEGER NOT NULL,
    name TEXT NOT NULL,
    quality INTEGER DEFAULT 1,
    item_level INTEGER DEFAULT 0,
    slot_name TEXT DEFAULT '',
    equip_type TEXT DEFAULT '',
    is_weapon INTEGER NOT NULL DEFAULT 0,
    first_level INTEGER DEFAULT 1,
    min_level INTEGER DEFAULT 1,
    max_level INTEGER DEFAULT 1,
    first_zone TEXT DEFAULT '',
    equipped_sec INTEGER DEFAULT 0,
    kills_with INTEGER DEFAULT 0,
    first_seen_at TEXT NOT NULL,
    PRIMARY KEY (char_guid, item_id)
);

CREATE TABLE IF NOT EXISTS gear_history (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    occurred_at TEXT NOT NULL,
    level INTEGER DEFAULT 1,
    zone_name TEXT DEFAULT '',
    slot_name TEXT DEFAULT '',
    item_id INTEGER DEFAULT 0,
    name TEXT NOT NULL,
    quality INTEGER DEFAULT 1,
    equip_type TEXT DEFAULT '',
    prev_name TEXT DEFAULT '',
    prev_sec INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS server_profile (
    char_guid TEXT PRIMARY KEY REFERENCES characters(char_guid),
    completed_quests_total INTEGER DEFAULT 0,
    lifetime_hk INTEGER DEFAULT 0,
    pvp_rank_number INTEGER DEFAULT 0,
    pvp_rank_name TEXT DEFAULT '',
    profile_json TEXT DEFAULT '{}',
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_zone_sessions_char_level ON zone_sessions(char_guid, level);
CREATE INDEX IF NOT EXISTS idx_quest_events_char_level ON quest_events(char_guid, level);
CREATE INDEX IF NOT EXISTS idx_combat_stats_char_npc ON combat_stats(char_guid, npc_name);
CREATE INDEX IF NOT EXISTS idx_death_records_char_killer ON death_records(char_guid, killer_name);
CREATE INDEX IF NOT EXISTS idx_gold_ledger_char_time ON gold_ledger(char_guid, recorded_at);
CREATE INDEX IF NOT EXISTS idx_milestones_char_time ON milestones(char_guid, occurred_at);
CREATE INDEX IF NOT EXISTS idx_flight_records_char_time ON flight_records(char_guid, started_at);
CREATE INDEX IF NOT EXISTS idx_legacy_challenges_pct ON legacy_challenges(char_guid, completed, pct);
CREATE INDEX IF NOT EXISTS idx_legacy_unlocks_time ON legacy_unlocks(char_guid, unlocked_at);
"""


def ts_to_iso(ts: int | float | str | None) -> str:
    """Convert Unix epoch seconds (or ISO string) to UTC ISO-8601 string."""
    if ts is None:
        return datetime.now(timezone.utc).isoformat()
    if isinstance(ts, str):
        return ts
    return datetime.fromtimestamp(float(ts), tz=timezone.utc).isoformat()


def get_connection(db_path: Path | str = DEFAULT_DB_PATH) -> sqlite3.Connection:
    path = Path(db_path)
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(path))
    conn.row_factory = sqlite3.Row
    return conn


def init_db(db_path: Path | str = DEFAULT_DB_PATH) -> Path:
    path = Path(db_path)
    with get_connection(path) as conn:
        conn.executescript(SCHEMA_SQL)
    return path


def _as_list(value: Any) -> list[dict[str, Any]]:
    if isinstance(value, list):
        return [x for x in value if isinstance(x, dict)]
    if isinstance(value, dict):
        return [x for x in value.values() if isinstance(x, dict)]
    return []


def _pick_field(d: dict[str, Any], *keys: str, default: Any = None) -> Any:
    for k in keys:
        if k in d and d[k] is not None:
            return d[k]
    return default


def _stable_hash_int(seed: str, mod: int = 10_000_000) -> int:
    return (zlib.crc32(seed.encode("utf-8")) & 0xFFFFFFFF) % mod


def extract_gold_row(gl: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 long keys, Schema v8 verbose aliases, and short keys {t,d,c,z,l}."""
    raw_id = _pick_field(gl, "id")
    ts = _pick_field(gl, "recordedAt", "ts", "t", default=0)
    delta = _pick_field(gl, "deltaCopper", "delta", "d", default=0)
    balance = _pick_field(gl, "balanceCopper", "balance", "b", default=0)
    category = _pick_field(gl, "category", "c", default="other")
    zone = _pick_field(gl, "zone", "z", default="")
    level = _pick_field(gl, "level", "l", default=1)
    map_id = _pick_field(gl, "mapId", "m", default=0)
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "recordedAt": int(ts or 0),
        "deltaCopper": int(delta or 0),
        "balanceCopper": int(balance or 0),
        "category": str(category or "other"),
        "zone": str(zone or ""),
        "level": int(level or 1),
        "mapId": int(map_id or 0),
    }


def extract_zone_session_row(zs: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact zoneSessions entries ({m,z,sz,l,s,a,b,v,sid})."""
    raw_id = _pick_field(zs, "id")
    entered = _pick_field(zs, "enteredAt", "a", "ts", "t", default=0)
    left = _pick_field(zs, "leftAt", "b", "lt", default=entered)
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "sessionId": str(_pick_field(zs, "sessionId", "sid", default="") or ""),
        "level": int(_pick_field(zs, "level", "l", default=1) or 1),
        "mapId": int(_pick_field(zs, "mapId", "m", default=0) or 0),
        "zone": str(_pick_field(zs, "zone", "z", default="未知区域") or "未知区域"),
        "subzone": str(_pick_field(zs, "subzone", "sz", default="") or ""),
        "enteredAt": int(entered or 0),
        "leftAt": int(left or 0),
        "activeSeconds": int(_pick_field(zs, "activeSeconds", "activeSec", "sec", "s", default=0) or 0),
        "visits": int(_pick_field(zs, "visits", "v", default=1) or 1),
    }


def extract_quest_event_row(qe: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact questEvents entries ({q,n,l,m,z,t,a,x,c})."""
    raw_id = _pick_field(qe, "id")
    turned = int(_pick_field(qe, "turnedInAt", "t", default=0) or 0)
    accepted = int(_pick_field(qe, "acceptedAt", "a", default=turned) or turned)
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "questId": int(_pick_field(qe, "questId", "q", default=0) or 0),
        "title": str(_pick_field(qe, "title", "n", default="未知任务") or "未知任务"),
        "level": int(_pick_field(qe, "level", "l", default=1) or 1),
        "mapId": int(_pick_field(qe, "mapId", "m", default=0) or 0),
        "zone": str(_pick_field(qe, "zone", "z", default="") or ""),
        "acceptedAt": accepted,
        "turnedInAt": turned,
        "xpReward": int(_pick_field(qe, "xpReward", "x", default=0) or 0),
        "copperReward": int(_pick_field(qe, "copperReward", "c", default=0) or 0),
    }


def extract_death_record_row(dr: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact deathRecords entries ({l,m,z,sz,x,y,i,t,k,sp,dm})."""
    raw_id = _pick_field(dr, "id")
    zone = str(_pick_field(dr, "zone", "z", default="") or "")
    subzone = str(_pick_field(dr, "subzone", "sz", default=zone) or "")
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "level": int(_pick_field(dr, "level", "l", default=1) or 1),
        "mapId": int(_pick_field(dr, "mapId", "m", default=0) or 0),
        "zone": zone,
        "subzone": subzone,
        "diedAt": int(_pick_field(dr, "diedAt", "t", default=0) or 0),
        "killerName": str(_pick_field(dr, "killerName", "k", default="未知敌人") or "未知敌人"),
        "killingSpell": str(_pick_field(dr, "killingSpell", "sp", default="") or ""),
        "damageAmount": int(_pick_field(dr, "damageAmount", "dm", default=0) or 0),
    }


def extract_milestone_row(ms: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact milestones entries ({l,t,ty,n,m,z,sz,d})."""
    raw_id = _pick_field(ms, "id")
    zone = str(_pick_field(ms, "zone", "z", default="") or "")
    subzone = str(_pick_field(ms, "subzone", "sz", default=zone) or "")
    detail = _pick_field(ms, "detail", "d", default={})
    if not isinstance(detail, (dict, list)):
        detail = {}
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "level": int(_pick_field(ms, "level", "l", default=1) or 1),
        "occurredAt": _pick_field(ms, "occurredAt", "recordedAt", "t", default=0),
        "type": str(_pick_field(ms, "type", "ty", default="custom") or "custom"),
        "title": str(_pick_field(ms, "title", "n", default="") or ""),
        "mapId": int(_pick_field(ms, "mapId", "m", default=0) or 0),
        "zone": zone,
        "subzone": subzone,
        "detail": detail,
        "screenshotPath": str(_pick_field(ms, "screenshotPath", default="") or ""),
    }


def extract_party_companion(info: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact partyTime entries ({s,l,f,c,ct,lv,g,id,z,dr,bk,ld,lda,ldk,nt,r,nm})."""
    return {
        "name": str(_pick_field(info, "name", "nm", default="") or ""),
        "guid": str(_pick_field(info, "guid", "id", default="") or ""),
        "className": str(_pick_field(info, "className", "c", default="") or ""),
        "classToken": str(_pick_field(info, "classToken", "ct", default="") or ""),
        "seconds": int(_pick_field(info, "seconds", "s", default=0) or 0),
        "lastSeen": int(_pick_field(info, "lastSeen", "l", default=0) or 0),
        "firstSeen": int(_pick_field(info, "firstSeen", "f", default=0) or 0),
        "level": int(_pick_field(info, "level", "lv", default=0) or 0),
        "guild": str(_pick_field(info, "guild", "g", default="") or ""),
        "lastZone": str(_pick_field(info, "lastZone", "z", default="") or ""),
        "dungeonRuns": int(_pick_field(info, "dungeonRuns", "dr", default=0) or 0),
        "bossKillsTogether": int(_pick_field(info, "bossKillsTogether", "bk", default=0) or 0),
        "lastDungeon": str(_pick_field(info, "lastDungeon", "ld", default="") or ""),
        "lastDungeonAt": int(_pick_field(info, "lastDungeonAt", "lda", default=0) or 0),
        "lastDungeonKind": str(_pick_field(info, "lastDungeonKind", "ldk", default="") or ""),
        "note": str(_pick_field(info, "note", "nt", default="") or ""),
        "runs": _pick_field(info, "runs", "r", default=None),
    }


def extract_flight_record_row(fl: dict[str, Any]) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact flightRecords entries ({l,s,e,d,fm,fz,fs,fn,tm,tz,ts,tn,c})."""
    raw_id = _pick_field(fl, "id")
    from_zone = str(_pick_field(fl, "fromZone", "fz", default="未知起点") or "未知起点")
    to_zone = str(_pick_field(fl, "toZone", "tz", default="未知终点") or "未知终点")
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "level": int(_pick_field(fl, "level", "l", default=1) or 1),
        "startedAt": int(_pick_field(fl, "startedAt", "s", default=0) or 0),
        "landedAt": int(_pick_field(fl, "landedAt", "e", default=0) or 0),
        "durationSec": int(_pick_field(fl, "durationSec", "d", default=0) or 0),
        "fromMapId": int(_pick_field(fl, "fromMapId", "fm", default=0) or 0),
        "fromZone": from_zone,
        "fromSubzone": str(_pick_field(fl, "fromSubzone", "fs", default="") or ""),
        "toMapId": int(_pick_field(fl, "toMapId", "tm", default=0) or 0),
        "toZone": to_zone,
        "toSubzone": str(_pick_field(fl, "toSubzone", "ts", default="") or ""),
        "costCopper": int(_pick_field(fl, "costCopper", "c", default=0) or 0),
    }


def extract_gear_catalog_entry(rec: dict[str, Any], fallback_item_id: Any = 0) -> dict[str, Any]:
    """Normalize Schema <=7 and Schema v8 compact gearCatalog entries ({id,n,q,il,sl,sn,et,ic,lk,es,kw,fl,ml,mn,fs,ls,fz,iw,ot,oz,os})."""
    iid = int(_pick_field(rec, "itemId", "id", default=fallback_item_id) or 0)
    first_lv = int(_pick_field(rec, "firstLevel", "fl", default=1) or 1)
    min_lv = int(_pick_field(rec, "minLevel", "mn", default=first_lv) or first_lv)
    max_lv = int(_pick_field(rec, "maxLevel", "ml", default=first_lv) or first_lv)
    return {
        "itemId": iid,
        "name": str(_pick_field(rec, "name", "n", default=f"装备 #{iid}") or f"装备 #{iid}"),
        "quality": int(_pick_field(rec, "quality", "q", default=1) or 1),
        "itemLevel": int(_pick_field(rec, "itemLevel", "il", default=0) or 0),
        "slotId": int(_pick_field(rec, "slotId", "sl", default=0) or 0),
        "slotName": str(_pick_field(rec, "slotName", "sn", default="") or ""),
        "equipType": str(_pick_field(rec, "equipType", "et", default="") or ""),
        "isWeapon": bool(_pick_field(rec, "isWeapon", "iw", default=False)),
        "firstLevel": first_lv,
        "minLevel": min_lv,
        "maxLevel": max_lv,
        "firstZone": str(_pick_field(rec, "firstZone", "fz", default="") or ""),
        "equippedSec": int(_pick_field(rec, "equippedSec", "es", default=0) or 0),
        "killsWith": int(_pick_field(rec, "killsWith", "kw", default=0) or 0),
        "firstSeenAt": int(_pick_field(rec, "firstSeenAt", "fs", default=0) or 0),
        "lastSeenAt": int(_pick_field(rec, "lastSeenAt", "ls", default=0) or 0),
        "link": str(_pick_field(rec, "link", "lk", default="") or ""),
        "originType": str(_pick_field(rec, "originType", "ot", default="") or ""),
        "originZone": str(_pick_field(rec, "originZone", "oz", default="") or ""),
    }


_HERITAGE_CONTAINER_KEYS = ("items", "entries", "points", "byId", "records", "snapshot", "achievements")


def _resolve_cat_name_from_cats(cat_id: Any, cats: Any) -> str:
    if isinstance(cat_id, int) and cat_id > 0:
        if isinstance(cats, list) and cat_id <= len(cats) and isinstance(cats[cat_id - 1], str):
            return cats[cat_id - 1]
        if isinstance(cats, dict):
            val = cats.get(cat_id) or cats.get(str(cat_id))
            if isinstance(val, str):
                return val
    return ""


def _split_pipe(val: Any) -> list[str]:
    if isinstance(val, list):
        return [str(x) for x in val if isinstance(x, str) and x]
    if isinstance(val, str) and val:
        return [p for p in val.split("|") if p]
    return []


def _extract_zone_key_from_name(name: str) -> str:
    if name.startswith("探索") and len(name) > 2:
        return name[2:].strip()
    if name.startswith("Explore ") and len(name) > 8:
        return name[8:].strip()
    return ""


def extract_heritage_entries(
    raw: Any,
    default_is_explore: bool = False,
    account_heritage_cats: Any | None = None,
) -> list[dict[str, Any]]:
    """Extract normalized legacy/heritage achievement rows from list, id-keyed dict, compact v8 dict, or wrapper dict."""
    if raw is None:
        return []
    entries: list[dict[str, Any]] = []
    if isinstance(raw, dict):
        for container_k in _HERITAGE_CONTAINER_KEYS:
            inner = raw.get(container_k)
            if isinstance(inner, (list, dict)) and inner:
                return extract_heritage_entries(
                    inner,
                    default_is_explore=default_is_explore,
                    account_heritage_cats=account_heritage_cats,
                )
        for k, v in raw.items():
            if not isinstance(v, dict):
                continue
            item = dict(v)
            if not item.get("id"):
                try:
                    item["id"] = int(k)
                except (ValueError, TypeError):
                    if item.get("aid"):
                        item["id"] = int(item["aid"])
            entries.append(item)
    elif isinstance(raw, list):
        for v in raw:
            if isinstance(v, dict):
                item = dict(v)
                if not item.get("id") and item.get("aid"):
                    item["id"] = int(item["aid"])
                entries.append(item)

    normalized: list[dict[str, Any]] = []
    for item in entries:
        aid = int(item.get("id") or 0)
        if aid <= 0:
            continue
        name = str(_pick_field(item, "name", "n", default="") or "")
        cat_id = _pick_field(item, "catId", "c")
        cat_name = str(_pick_field(item, "catName", default="") or "")
        if not cat_name:
            cat_name = _resolve_cat_name_from_cats(cat_id, account_heritage_cats)
        done = bool(_pick_field(item, "completed", "done", default=False))
        cur_v = int(_pick_field(item, "cur", default=0) or 0)
        max_v = max(1, int(_pick_field(item, "max", default=1) or 1))
        if done and cur_v < max_v:
            cur_v = max_v
        raw_pct = item.get("pct")
        if raw_pct is None:
            pct = 100 if done else min(100, int((cur_v / max_v) * 100 + 0.5))
        else:
            pct = int(raw_pct)
        is_zone_exp = bool(_pick_field(item, "isZoneExplore", "ze", default=False))
        is_exp_meta = bool(_pick_field(item, "isExploreMeta", "em", default=False))
        is_exp = bool(item.get("isExplore") or is_zone_exp or is_exp_meta or default_is_explore)
        zone_key = str(item.get("zoneKey") or "")
        if not zone_key and is_zone_exp and name:
            zone_key = _extract_zone_key_from_name(name)
        earned_date = str(_pick_field(item, "earnedDate", "ed", default="") or "")
        crit_list = _split_pipe(_pick_field(item, "criteria", "cr"))
        done_names = _split_pipe(_pick_field(item, "doneNames", "dn"))
        missing_raw = item.get("missing")
        if isinstance(missing_raw, list):
            missing = [str(x) for x in missing_raw if isinstance(x, str) and x]
        elif done:
            missing = []
        elif crit_list:
            done_set = set(done_names)
            missing = [c for c in crit_list if c not in done_set]
        else:
            missing = []

        out_item = dict(item)
        out_item["id"] = aid
        if name:
            out_item["name"] = name
        if cat_name:
            out_item["catName"] = cat_name
        out_item["completed"] = done
        out_item["cur"] = cur_v
        out_item["max"] = max_v
        out_item["pct"] = pct
        out_item["isExplore"] = is_exp
        out_item["isZoneExplore"] = is_zone_exp
        out_item["isExploreMeta"] = is_exp_meta
        out_item["zoneKey"] = zone_key
        out_item["earnedDate"] = earned_date
        out_item["criteria"] = crit_list
        out_item["doneNames"] = done_names
        out_item["missing"] = missing
        normalized.append(out_item)
    return normalized


def decode_explore_state_value(
    base_entry: dict[str, Any] | None,
    state_val: Any,
) -> tuple[bool, int, int, int, list[str], list[str]]:
    """Decode Schema v8 per-char exploreState[achId] (true | int | 'cur:1,2,3' | dict)."""
    max_v = max(1, int((base_entry or {}).get("max") or 1))
    crit = _split_pipe((base_entry or {}).get("criteria") or (base_entry or {}).get("cr"))
    if state_val is True:
        return True, max_v, max_v, 100, list(crit), []
    if state_val is None or state_val is False or state_val == 0:
        return False, 0, max_v, 0, [], list(crit)

    cur = 0
    done_names: list[str] = []
    done_set: set[str] = set()
    explicit_missing: list[str] | None = None

    if isinstance(state_val, int):
        cur = state_val
    elif isinstance(state_val, str):
        if ":" in state_val:
            cur_s, list_s = state_val.split(":", 1)
            try:
                cur = int(cur_s)
            except ValueError:
                cur = 0
            for tok in list_s.split(","):
                tok = tok.strip()
                if not tok:
                    continue
                nm = ""
                if tok.isdigit():
                    idx = int(tok)
                    if 1 <= idx <= len(crit):
                        nm = crit[idx - 1]
                if not nm:
                    nm = tok
                if nm and nm not in done_set:
                    done_set.add(nm)
                    done_names.append(nm)
        else:
            try:
                cur = int(state_val)
            except ValueError:
                cur = 0
    elif isinstance(state_val, dict):
        if state_val.get("max"):
            max_v = max(max_v, int(state_val["max"]))
        if state_val.get("completed") or state_val.get("done"):
            return True, max_v, max_v, 100, list(crit) or _split_pipe(state_val.get("doneNames")), []
        cur = int(state_val.get("cur") or 0)
        for dn in _split_pipe(state_val.get("done") or state_val.get("doneNames")):
            if dn not in done_set:
                done_set.add(dn)
                done_names.append(dn)
        if isinstance(state_val.get("missing"), list):
            explicit_missing = [str(x) for x in state_val["missing"] if isinstance(x, str) and x]

    done = cur >= max_v and max_v > 0
    if done:
        cur = max_v
        missing: list[str] = []
        pct = 100
    else:
        missing = explicit_missing if explicit_missing is not None else [c for c in crit if c not in done_set]
        pct = min(100, int((cur / max_v) * 100 + 0.5)) if max_v > 0 else 0
    return done, cur, max_v, pct, done_names, missing


_ROLLED_GOLD_META_KEYS = frozenset(
    {
        "count",
        "rowsRolled",
        "cutoffTs",
        "beforeTs",
        "updatedAt",
        "lastRolledAt",
        "lastTs",
        "oldestTs",
        "firstTs",
        "topExpenses",
        "topIncomes",
        "maxSingleExpense",
        "dayNet",
        "byCat",
        "byCategory",
        "categories",
        "buckets",
        "byLevel",
        "levels",
        "totalIn",
        "totalOut",
        "totalIncome",
        "totalExpense",
        "income",
        "expense",
        "net",
        "version",
    }
)


def extract_rolled_up_gold_categories(rolled: Any) -> dict[str, tuple[int, int]]:
    """Extract {category: (income_copper, expense_copper)} from Schema v8 rolledUpGold."""
    if not isinstance(rolled, dict) or not rolled:
        return {}

    buckets: dict[str, tuple[int, int]] = {}

    def _add_bucket(cat_key: Any, val: Any) -> None:
        cat = str(cat_key or "other")
        if isinstance(val, dict):
            inc = int(_pick_field(val, "inc", "income", "in", "incomeCopper", "totalIncome", "totalIn", default=0) or 0)
            exp = abs(int(_pick_field(val, "exp", "expense", "out", "expenseCopper", "totalExpense", "totalOut", default=0) or 0))
            if inc == 0 and exp == 0 and "net" in val and isinstance(val["net"], (int, float)):
                net_v = int(val["net"])
                if net_v >= 0:
                    inc = net_v
                else:
                    exp = abs(net_v)
            if inc > 0 or exp > 0:
                prev_in, prev_out = buckets.get(cat, (0, 0))
                buckets[cat] = (prev_in + inc, prev_out + exp)
        elif isinstance(val, (int, float)) and not isinstance(val, bool):
            iv = int(val)
            if iv != 0:
                prev_in, prev_out = buckets.get(cat, (0, 0))
                if iv > 0:
                    buckets[cat] = (prev_in + iv, prev_out)
                else:
                    buckets[cat] = (prev_in, prev_out + abs(iv))

    cat_src = None
    for ck in ("byCat", "byCategory", "categories", "buckets"):
        if isinstance(rolled.get(ck), dict) and rolled[ck]:
            cat_src = rolled[ck]
            break

    if isinstance(cat_src, dict):
        for ck, cv in cat_src.items():
            _add_bucket(ck, cv)
    else:
        # Flat category map shape: { "quest": {income=..., expense=...}, "repair": -5000 }
        for ck, cv in rolled.items():
            if str(ck) in _ROLLED_GOLD_META_KEYS:
                continue
            _add_bucket(ck, cv)

    if not buckets:
        tot_in = int(_pick_field(rolled, "totalIn", "totalIncome", "income", default=0) or 0)
        tot_out = abs(int(_pick_field(rolled, "totalOut", "totalExpense", "expense", default=0) or 0))
        if tot_in > 0 or tot_out > 0:
            buckets["rollup"] = (tot_in, tot_out)

    return buckets


def extract_rolled_up_top_expenses(rolled: Any) -> list[dict[str, Any]]:
    """Extract individual rolled-up topExpenses ({t,a,l,c,z} or {recordedAt,deltaCopper,...})."""
    if not isinstance(rolled, dict):
        return []
    out: list[dict[str, Any]] = []
    for raw in _as_list(rolled.get("topExpenses")):
        amt = abs(int(_pick_field(raw, "a", "amount", "deltaCopper", "delta", "d", default=0) or 0))
        if amt <= 0:
            continue
        out.append(
            {
                "recordedAt": int(_pick_field(raw, "t", "recordedAt", "ts", default=0) or 0),
                "amount": amt,
                "level": int(_pick_field(raw, "l", "level", default=1) or 1),
                "category": str(_pick_field(raw, "c", "category", default="other") or "other"),
                "zone": str(_pick_field(raw, "z", "zone", default="") or ""),
                "mapId": int(_pick_field(raw, "m", "mapId", default=0) or 0),
            }
        )
    return out


def extract_zone_time_totals(raw: Any) -> list[dict[str, Any]]:
    """Extract rolled-up zone duration records from Schema v8 zoneTimeTotals ({m,z,s,v,lo,hi,a,b} or {zone: sec})."""
    if not isinstance(raw, dict) or not raw:
        return []
    out: list[dict[str, Any]] = []
    for k, v in raw.items():
        if isinstance(v, (int, float)) and not isinstance(v, bool):
            sec = int(v)
            if sec > 0:
                zone_name = str(k)
                map_id = int(k) if isinstance(k, int) else 0
                out.append({"key": str(k), "zone": zone_name, "mapId": map_id, "seconds": sec, "level": 0, "enteredAt": 0, "leftAt": 0})
        elif isinstance(v, dict):
            sec = int(_pick_field(v, "s", "seconds", "sec", "activeSeconds", "activeSec", "totalSec", default=0) or 0)
            if sec <= 0:
                continue
            fallback_name = str(k)
            if fallback_name.startswith("n:"):
                fallback_name = fallback_name[2:]
            zone_name = str(_pick_field(v, "z", "zone", "name", default=fallback_name) or fallback_name)
            map_id = int(_pick_field(v, "m", "mapId", default=int(k) if isinstance(k, int) else 0) or 0)
            level = int(_pick_field(v, "hi", "maxLv", "level", "lo", "minLv", default=0) or 0)
            entered = int(_pick_field(v, "a", "enteredAt", default=0) or 0)
            left = int(_pick_field(v, "b", "leftAt", default=0) or 0)
            out.append({"key": str(k), "zone": zone_name, "mapId": map_id, "seconds": sec, "level": level, "enteredAt": entered, "leftAt": left})
    return out


def upsert_character_bundle(
    conn: sqlite3.Connection,
    char_guid: str,
    char_data: dict[str, Any],
    screenshot_matcher: Any | None = None,
    account_heritage: Any | None = None,
    account_heritage_cats: Any | None = None,
) -> dict[str, int]:
    """Idempotently upsert one character's SavedVariables table into SQLite."""
    meta = char_data.get("meta") or {}
    summary = char_data.get("summary") or {}
    now_iso = datetime.now(timezone.utc).isoformat()

    conn.execute(
        """
        INSERT INTO characters (
            char_guid, name, realm, faction, race, class_token, class_name,
            game_flavor, current_level, total_played_sec, level_played_sec,
            last_money_copper, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(char_guid) DO UPDATE SET
            name = excluded.name,
            realm = excluded.realm,
            faction = excluded.faction,
            race = excluded.race,
            class_token = excluded.class_token,
            class_name = excluded.class_name,
            game_flavor = excluded.game_flavor,
            current_level = MAX(characters.current_level, excluded.current_level),
            total_played_sec = MAX(characters.total_played_sec, excluded.total_played_sec),
            level_played_sec = excluded.level_played_sec,
            last_money_copper = excluded.last_money_copper,
            updated_at = excluded.updated_at
        """,
        (
            char_guid,
            str(meta.get("name") or "Unknown"),
            str(meta.get("realm") or "Unknown"),
            str(meta.get("faction") or ""),
            str(meta.get("race") or ""),
            str(meta.get("classToken") or ""),
            str(meta.get("className") or ""),
            str(meta.get("flavor") or "forever"),
            int(summary.get("currentLevel") or 1),
            int(summary.get("totalPlayedSec") or 0),
            int(summary.get("levelPlayedSec") or 0),
            int(summary.get("lastMoney") or 0),
            ts_to_iso(meta.get("createdAt")),
            now_iso,
        ),
    )

    counts = {
        "sessions": 0,
        "levels": 0,
        "zones": 0,
        "quests": 0,
        "combat_rows": 0,
        "deaths": 0,
        "gold_rows": 0,
        "milestones": 0,
        "companions": 0,
        "flights": 0,
        "legacy_challenges": 0,
        "legacy_unlocks": 0,
        "armory_categories": 0,
        "gear_catalog": 0,
        "gear_history": 0,
    }

    for s in _as_list(char_data.get("sessions")):
        sid = str(s.get("sessionId") or "")
        if not sid:
            continue
        conn.execute(
            """
            INSERT INTO sessions (
                session_id, char_guid, login_at, logout_at, active_seconds,
                afk_seconds, xp_gained, copper_delta, start_level, end_level
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(session_id) DO UPDATE SET
                logout_at = excluded.logout_at,
                active_seconds = MAX(sessions.active_seconds, excluded.active_seconds),
                afk_seconds = MAX(sessions.afk_seconds, excluded.afk_seconds),
                xp_gained = MAX(sessions.xp_gained, excluded.xp_gained),
                copper_delta = excluded.copper_delta,
                end_level = MAX(sessions.end_level, excluded.end_level)
            """,
            (
                sid,
                char_guid,
                ts_to_iso(s.get("loginAt")),
                ts_to_iso(s.get("logoutAt")),
                int(s.get("activeSeconds") or 0),
                int(s.get("afkSeconds") or 0),
                int(s.get("xpGained") or 0),
                int(s.get("copperDelta") or 0),
                int(s.get("startLevel") or 1),
                int(s.get("endLevel") or 1),
            ),
        )
        counts["sessions"] += 1

    for idx, lv in enumerate(_as_list(char_data.get("levelHistory")), start=1):
        reached_raw = lv.get("reachedAt")
        shot = screenshot_matcher(reached_raw) if screenshot_matcher else ""
        conn.execute(
            """
            INSERT INTO level_history (
                char_guid, source_id, level, reached_at, level_played_sec,
                total_played_sec, map_id, zone_name, subzone_name, trigger_source,
                screenshot_path
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, level) DO UPDATE SET
                level_played_sec = excluded.level_played_sec,
                total_played_sec = MAX(level_history.total_played_sec, excluded.total_played_sec),
                trigger_source = COALESCE(NULLIF(excluded.trigger_source, ''), level_history.trigger_source),
                screenshot_path = COALESCE(NULLIF(excluded.screenshot_path, ''), level_history.screenshot_path)
            """,
            (
                char_guid,
                int(lv.get("id") or idx),
                int(lv.get("level") or 1),
                ts_to_iso(reached_raw),
                int(lv.get("levelPlayedSec") or 0),
                int(lv.get("totalPlayedSec") or 0),
                int(lv.get("mapId") or 0),
                str(lv.get("zone") or ""),
                str(lv.get("subzone") or ""),
                str(lv.get("triggerSource") or ""),
                shot or str(lv.get("screenshotPath") or ""),
            ),
        )
        counts["levels"] += 1

    zone_seen_keys: dict[tuple[Any, ...], int] = {}
    zone_name_to_map_id: dict[str, int] = {}
    for idx, raw_zs in enumerate(_as_list(char_data.get("zoneSessions")), start=1):
        zs = extract_zone_session_row(raw_zs)
        if zs["mapId"] > 0 and zs["zone"]:
            zone_name_to_map_id.setdefault(zs["zone"], zs["mapId"])
        if zs["id"] > 0:
            src_id = zs["id"]
        else:
            fp = (zs["sessionId"], zs["mapId"], zs["enteredAt"], zs["zone"], zs["activeSeconds"])
            dup = zone_seen_keys.get(fp, 0)
            zone_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"zs|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO zone_sessions (
                char_guid, source_id, session_id, level, map_id, zone_name,
                subzone_name, entered_at, left_at, active_seconds
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                left_at = excluded.left_at,
                active_seconds = MAX(zone_sessions.active_seconds, excluded.active_seconds)
            """,
            (
                char_guid,
                src_id,
                zs["sessionId"],
                zs["level"],
                zs["mapId"],
                zs["zone"],
                zs["subzone"],
                ts_to_iso(zs["enteredAt"]),
                ts_to_iso(zs["leftAt"]),
                zs["activeSeconds"],
            ),
        )
        counts["zones"] += 1

    # Schema v8 lossless zone time rollup (summary.zoneTimeTotals or top-level char_data.zoneTimeTotals)
    zone_totals_raw = summary.get("zoneTimeTotals") or char_data.get("zoneTimeTotals")
    for zt in extract_zone_time_totals(zone_totals_raw):
        inferred_map_id = zt["mapId"] or zone_name_to_map_id.get(zt["zone"], 0)
        rollup_src_id = -(100_000 + _stable_hash_int(f"zt|{zt['key']}|{zt['zone']}", 10_000_000))
        conn.execute(
            """
            INSERT INTO zone_sessions (
                char_guid, source_id, session_id, level, map_id, zone_name,
                subzone_name, entered_at, left_at, active_seconds
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                map_id = MAX(zone_sessions.map_id, excluded.map_id),
                active_seconds = MAX(zone_sessions.active_seconds, excluded.active_seconds)
            """,
            (
                char_guid,
                rollup_src_id,
                "rollup",
                zt["level"],
                inferred_map_id,
                zt["zone"],
                "",
                ts_to_iso(zt["enteredAt"]) if zt.get("enteredAt") else "",
                ts_to_iso(zt["leftAt"]) if zt.get("leftAt") else "",
                zt["seconds"],
            ),
        )
        counts["zones"] += 1

    quest_seen_keys: dict[tuple[Any, ...], int] = {}
    for idx, raw_qe in enumerate(_as_list(char_data.get("questEvents")), start=1):
        qe = extract_quest_event_row(raw_qe)
        if qe["id"] > 0:
            src_id = qe["id"]
        else:
            fp = (qe["questId"], qe["turnedInAt"], qe["title"], qe["level"])
            dup = quest_seen_keys.get(fp, 0)
            quest_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"qe|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO quest_events (
                char_guid, source_id, quest_id, quest_title, level, map_id,
                zone_name, accepted_at, turned_in_at, xp_reward, copper_reward
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                src_id,
                qe["questId"],
                qe["title"],
                qe["level"],
                qe["mapId"],
                qe["zone"],
                ts_to_iso(qe["acceptedAt"]),
                ts_to_iso(qe["turnedInAt"]),
                qe["xpReward"],
                qe["copperReward"],
            ),
        )
        counts["quests"] += 1

    combat_map = char_data.get("combatStats") or {}
    if isinstance(combat_map, dict):
        for composite_key, kill_count in combat_map.items():
            parts = str(composite_key).split("|")
            if len(parts) < 6:
                continue
            stat_date, lv_s, map_s, npc_id_s, npc_name, npc_rank = (
                parts[0],
                parts[1],
                parts[2],
                parts[3],
                parts[4],
                parts[5],
            )
            conn.execute(
                """
                INSERT INTO combat_stats (
                    char_guid, stat_date, level, map_id, npc_id, npc_name,
                    npc_rank, kill_count
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, stat_date, level, map_id, npc_id, npc_name, npc_rank)
                DO UPDATE SET kill_count = MAX(combat_stats.kill_count, excluded.kill_count)
                """,
                (
                    char_guid,
                    stat_date,
                    int(lv_s or 1),
                    int(map_s or 0),
                    int(npc_id_s or 0),
                    npc_name,
                    npc_rank or "normal",
                    int(kill_count or 0),
                ),
            )
            counts["combat_rows"] += 1

    death_seen_keys: dict[tuple[Any, ...], int] = {}
    for idx, raw_dr in enumerate(_as_list(char_data.get("deathRecords")), start=1):
        dr = extract_death_record_row(raw_dr)
        if dr["id"] > 0:
            src_id = dr["id"]
        else:
            fp = (dr["diedAt"], dr["killerName"], dr["mapId"], dr["level"])
            dup = death_seen_keys.get(fp, 0)
            death_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"dr|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO death_records (
                char_guid, source_id, level, map_id, zone_name, subzone_name,
                died_at, killer_name, killing_spell, damage_amount
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                src_id,
                dr["level"],
                dr["mapId"],
                dr["zone"],
                dr["subzone"],
                ts_to_iso(dr["diedAt"]),
                dr["killerName"],
                dr["killingSpell"],
                dr["damageAmount"],
            ),
        )
        counts["deaths"] += 1

    gold_seen_keys: dict[tuple[Any, ...], int] = {}
    for idx, raw_gl in enumerate(_as_list(char_data.get("goldLedger")), start=1):
        gl = extract_gold_row(raw_gl)
        if gl["id"] > 0:
            src_id = gl["id"]
        else:
            fp = (gl["recordedAt"], gl["category"], gl["deltaCopper"], gl["zone"], gl["level"])
            dup = gold_seen_keys.get(fp, 0)
            gold_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"gl|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO gold_ledger (
                char_guid, source_id, level, map_id, zone_name, recorded_at,
                delta_copper, balance_copper, category
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                src_id,
                gl["level"],
                gl["mapId"],
                gl["zone"],
                ts_to_iso(gl["recordedAt"]),
                gl["deltaCopper"],
                gl["balanceCopper"],
                gl["category"],
            ),
        )
        counts["gold_rows"] += 1

    # Schema v8 lossless gold ledger rollup (char_data.rolledUpGold or summary.rolledUpGold)
    rolled_gold_raw = char_data.get("rolledUpGold") or summary.get("rolledUpGold")
    if isinstance(rolled_gold_raw, dict) and rolled_gold_raw:
        cutoff_ts = _pick_field(rolled_gold_raw, "cutoffTs", "beforeTs", "updatedAt", "lastRolledAt", default=0)
        for cat, (inc_c, exp_c) in extract_rolled_up_gold_categories(rolled_gold_raw).items():
            base_h = _stable_hash_int(f"rg|{cat}", 5_000_000)
            if inc_c > 0:
                conn.execute(
                    """
                    INSERT INTO gold_ledger (
                        char_guid, source_id, level, map_id, zone_name, recorded_at,
                        delta_copper, balance_copper, category
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    ON CONFLICT(char_guid, source_id) DO UPDATE SET
                        delta_copper = MAX(gold_ledger.delta_copper, excluded.delta_copper)
                    """,
                    (
                        char_guid,
                        -(100_000 + base_h * 2),
                        0,
                        0,
                        "[历史汇总]",
                        ts_to_iso(cutoff_ts),
                        inc_c,
                        0,
                        cat,
                    ),
                )
                counts["gold_rows"] += 1
            if exp_c > 0:
                conn.execute(
                    """
                    INSERT INTO gold_ledger (
                        char_guid, source_id, level, map_id, zone_name, recorded_at,
                        delta_copper, balance_copper, category
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                    ON CONFLICT(char_guid, source_id) DO UPDATE SET
                        delta_copper = MIN(gold_ledger.delta_copper, excluded.delta_copper)
                    """,
                    (
                        char_guid,
                        -(100_000 + base_h * 2 + 1),
                        0,
                        0,
                        "[历史汇总]",
                        ts_to_iso(cutoff_ts),
                        -exp_c,
                        0,
                        cat,
                    ),
                )
                counts["gold_rows"] += 1

        # Preserve historical individual topExpenses under source_id <= -20_000_000 (excluded from by_category sums, included in biggest_expenses)
        top_exp_seen: dict[tuple[Any, ...], int] = {}
        for te in extract_rolled_up_top_expenses(rolled_gold_raw):
            fp = (te["recordedAt"], te["category"], te["amount"], te["level"], te["zone"])
            dup = top_exp_seen.get(fp, 0)
            top_exp_seen[fp] = dup + 1
            te_src_id = -(20_000_000 + _stable_hash_int(f"te|{fp}|{dup}", 10_000_000))
            conn.execute(
                """
                INSERT INTO gold_ledger (
                    char_guid, source_id, level, map_id, zone_name, recorded_at,
                    delta_copper, balance_copper, category
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, source_id) DO NOTHING
                """,
                (
                    char_guid,
                    te_src_id,
                    te["level"],
                    te["mapId"],
                    te["zone"],
                    ts_to_iso(te["recordedAt"]),
                    -te["amount"],
                    0,
                    te["category"],
                ),
            )

    ms_seen_keys: dict[tuple[Any, ...], int] = {}
    for idx, raw_ms in enumerate(_as_list(char_data.get("milestones")), start=1):
        ms = extract_milestone_row(raw_ms)
        occ_raw = ms["occurredAt"]
        shot = screenshot_matcher(occ_raw) if screenshot_matcher else ""
        if ms["id"] > 0:
            src_id = ms["id"]
        else:
            fp = (ms["type"], int(occ_raw or 0), ms["title"], ms["level"])
            dup = ms_seen_keys.get(fp, 0)
            ms_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"ms|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO milestones (
                char_guid, source_id, level, occurred_at, milestone_type, title,
                map_id, zone_name, subzone_name, detail_json, screenshot_path
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                screenshot_path = COALESCE(NULLIF(excluded.screenshot_path, ''), milestones.screenshot_path)
            """,
            (
                char_guid,
                src_id,
                ms["level"],
                ts_to_iso(occ_raw),
                ms["type"],
                ms["title"],
                ms["mapId"],
                ms["zone"],
                ms["subzone"],
                json.dumps(ms["detail"], ensure_ascii=False),
                shot or ms["screenshotPath"],
            ),
        )
        counts["milestones"] += 1

    party_map = char_data.get("partyTime") or {}
    if isinstance(party_map, dict):
        for companion_name, raw_info in party_map.items():
            if not isinstance(raw_info, dict):
                continue
            info = extract_party_companion(raw_info)
            conn.execute(
                """
                INSERT INTO party_companions (
                    char_guid, companion_name, class_name, together_seconds, last_seen_at
                ) VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, companion_name) DO UPDATE SET
                    class_name = COALESCE(NULLIF(excluded.class_name, ''), party_companions.class_name),
                    together_seconds = MAX(party_companions.together_seconds, excluded.together_seconds),
                    last_seen_at = excluded.last_seen_at
                """,
                (
                    char_guid,
                    str(companion_name),
                    info["className"],
                    info["seconds"],
                    ts_to_iso(info["lastSeen"]),
                ),
            )
            counts["companions"] += 1

    fl_seen_keys: dict[tuple[Any, ...], int] = {}
    for idx, raw_fl in enumerate(_as_list(char_data.get("flightRecords")), start=1):
        fl = extract_flight_record_row(raw_fl)
        if fl["id"] > 0:
            src_id = fl["id"]
        else:
            fp = (fl["startedAt"], fl["fromZone"], fl["toZone"], fl["durationSec"])
            dup = fl_seen_keys.get(fp, 0)
            fl_seen_keys[fp] = dup + 1
            src_id = 1_000_000_000 + _stable_hash_int(f"fl|{fp}|{dup}", 1_000_000_000)
        conn.execute(
            """
            INSERT INTO flight_records (
                char_guid, source_id, level, started_at, landed_at, duration_sec,
                from_map_id, from_zone, from_subzone, to_map_id, to_zone, to_subzone, cost_copper
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                src_id,
                fl["level"],
                ts_to_iso(fl["startedAt"]),
                ts_to_iso(fl["landedAt"]),
                fl["durationSec"],
                fl["fromMapId"],
                fl["fromZone"],
                fl["fromSubzone"],
                fl["toMapId"],
                fl["toZone"],
                fl["toSubzone"],
                fl["costCopper"],
            ),
        )
        counts["flights"] += 1

    # Combine top-level Schema v8 accountHeritage (+ accountHeritageCats) + per-char exploreState + legacySnapshot
    merged_legacy: dict[int, dict[str, Any]] = {}

    def _overlay_legacy(entry: dict[str, Any]) -> None:
        aid = int(entry.get("id") or 0)
        if aid <= 0:
            return
        cur = merged_legacy.get(aid)
        if not cur:
            merged_legacy[aid] = dict(entry)
            return
        done = bool(cur.get("completed")) or bool(entry.get("completed"))
        max_v = max(int(cur.get("max") or 1), int(entry.get("max") or 1))
        cur_v = max_v if done else max(int(cur.get("cur") or 0), int(entry.get("cur") or 0))
        pct = 100 if done else max(int(cur.get("pct") or 0), int(entry.get("pct") or 0))
        updated = dict(cur)
        for k, v in entry.items():
            if v is not None and (k not in updated or updated[k] in (None, "", [])):
                updated[k] = v
        updated["completed"] = done
        updated["cur"] = cur_v
        updated["max"] = max_v
        updated["pct"] = pct
        updated["isExplore"] = bool(cur.get("isExplore")) or bool(entry.get("isExplore"))
        if done:
            updated["missing"] = []
        elif int(entry.get("cur") or 0) >= int(cur.get("cur") or 0) and entry.get("missing") is not None:
            updated["missing"] = entry.get("missing")
        merged_legacy[aid] = updated

    for lc in extract_heritage_entries(
        account_heritage,
        default_is_explore=False,
        account_heritage_cats=account_heritage_cats,
    ):
        _overlay_legacy(lc)

    # Decode compact per-char exploreState[achId] (true | int | "cur:1,2,3" | dict) against accountHeritage definitions
    explore_state = char_data.get("exploreState")
    if isinstance(explore_state, dict):
        for k_es, v_es in explore_state.items():
            if isinstance(v_es, dict):
                for lc in extract_heritage_entries({k_es: v_es}, default_is_explore=True, account_heritage_cats=account_heritage_cats):
                    _overlay_legacy(lc)
                continue
            try:
                aid = int(k_es)
            except (ValueError, TypeError):
                continue
            if aid <= 0:
                continue
            base = merged_legacy.get(aid)
            done, cur_v, max_v, pct, done_names, missing = decode_explore_state_value(base, v_es)
            entry = dict(base) if base else {"id": aid, "isExplore": True, "isZoneExplore": True}
            entry["id"] = aid
            entry["isExplore"] = True
            entry["completed"] = done
            entry["cur"] = cur_v
            entry["max"] = max_v
            entry["pct"] = pct
            entry["doneNames"] = done_names
            entry["missing"] = missing
            merged_legacy[aid] = entry
    elif isinstance(explore_state, list):
        for lc in extract_heritage_entries(explore_state, default_is_explore=True, account_heritage_cats=account_heritage_cats):
            _overlay_legacy(lc)

    for lc in extract_heritage_entries(
        char_data.get("legacySnapshot"),
        default_is_explore=False,
        account_heritage_cats=account_heritage_cats,
    ):
        _overlay_legacy(lc)

    for aid in sorted(merged_legacy.keys()):
        lc = merged_legacy[aid]
        missing_raw = lc.get("missing")
        missing_list = [str(x) for x in missing_raw] if isinstance(missing_raw, list) else []
        conn.execute(
            """
            INSERT INTO legacy_challenges (
                char_guid, achievement_id, cat_name, name, completed, cur_val, max_val,
                pct, is_explore, zone_key, missing_json, earned_date
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, achievement_id) DO UPDATE SET
                cat_name = excluded.cat_name,
                name = excluded.name,
                completed = MAX(legacy_challenges.completed, excluded.completed),
                cur_val = MAX(legacy_challenges.cur_val, excluded.cur_val),
                max_val = MAX(legacy_challenges.max_val, excluded.max_val),
                pct = MAX(legacy_challenges.pct, excluded.pct),
                is_explore = MAX(legacy_challenges.is_explore, excluded.is_explore),
                zone_key = COALESCE(NULLIF(excluded.zone_key, ''), legacy_challenges.zone_key),
                missing_json = CASE WHEN MAX(legacy_challenges.completed, excluded.completed) = 1 THEN '[]' ELSE excluded.missing_json END,
                earned_date = COALESCE(NULLIF(excluded.earned_date, ''), legacy_challenges.earned_date)
            """,
            (
                char_guid,
                aid,
                str(lc.get("catName") or ("探索" if lc.get("isExplore") else "传承挑战")),
                str(lc.get("name") or f"传承 #{aid}"),
                1 if lc.get("completed") else 0,
                int(lc.get("cur") or 0),
                int(lc.get("max") or 1),
                int(lc.get("pct") or 0),
                1 if lc.get("isExplore") else 0,
                str(lc.get("zoneKey") or ""),
                json.dumps(missing_list, ensure_ascii=False),
                str(lc.get("earnedDate") or ""),
            ),
        )
        counts["legacy_challenges"] += 1

    for idx, lu in enumerate(_as_list(char_data.get("legacyUnlocks")), start=1):
        conn.execute(
            """
            INSERT INTO legacy_unlocks (
                char_guid, source_id, achievement_id, name, cat_name, is_explore,
                level, map_id, zone_name, subzone_name, zone_seconds_at_unlock, unlocked_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                int(lu.get("id") or idx),
                int(lu.get("achievementId") or 0),
                str(lu.get("name") or ""),
                str(lu.get("catName") or "传承挑战"),
                1 if lu.get("isExplore") else 0,
                int(lu.get("level") or 1),
                int(lu.get("mapId") or 0),
                str(lu.get("zone") or ""),
                str(lu.get("subzone") or ""),
                int(lu.get("zoneSecondsAtUnlock") or 0),
                ts_to_iso(lu.get("unlockedAt")),
            ),
        )
        counts["legacy_unlocks"] += 1

    arm_snap = char_data.get("armorySnapshot")
    if isinstance(arm_snap, dict):
        for cat in _as_list(arm_snap.get("categories")):
            cid = int(cat.get("id") or 0)
            if cid <= 0:
                continue
            conn.execute(
                """
                INSERT INTO armory_categories (char_guid, cat_id, name, is_weapon, collected, total, pct)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, cat_id) DO UPDATE SET
                    name = excluded.name,
                    is_weapon = excluded.is_weapon,
                    collected = MAX(armory_categories.collected, excluded.collected),
                    total = MAX(armory_categories.total, excluded.total),
                    pct = MAX(armory_categories.pct, excluded.pct)
                """,
                (
                    char_guid,
                    cid,
                    str(cat.get("name") or f"分类 #{cid}"),
                    1 if cat.get("isWeapon") else 0,
                    int(cat.get("collected") or 0),
                    int(cat.get("total") or 0),
                    int(cat.get("pct") or 0),
                ),
            )
            counts["armory_categories"] += 1

    gear_cat = char_data.get("gearCatalog")
    if isinstance(gear_cat, dict):
        for k_item, raw_rec in gear_cat.items():
            if not isinstance(raw_rec, dict):
                continue
            rec = extract_gear_catalog_entry(raw_rec, fallback_item_id=k_item)
            iid = rec["itemId"]
            if iid <= 0:
                continue
            conn.execute(
                """
                INSERT INTO gear_catalog (
                    char_guid, item_id, name, quality, item_level, slot_name, equip_type,
                    is_weapon, first_level, min_level, max_level, first_zone,
                    equipped_sec, kills_with, first_seen_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, item_id) DO UPDATE SET
                    name = excluded.name,
                    quality = excluded.quality,
                    item_level = MAX(gear_catalog.item_level, excluded.item_level),
                    equip_type = COALESCE(NULLIF(excluded.equip_type, ''), gear_catalog.equip_type),
                    min_level = MIN(gear_catalog.min_level, excluded.min_level),
                    max_level = MAX(gear_catalog.max_level, excluded.max_level),
                    equipped_sec = MAX(gear_catalog.equipped_sec, excluded.equipped_sec),
                    kills_with = MAX(gear_catalog.kills_with, excluded.kills_with)
                """,
                (
                    char_guid,
                    iid,
                    rec["name"],
                    rec["quality"],
                    rec["itemLevel"],
                    rec["slotName"],
                    rec["equipType"],
                    1 if rec["isWeapon"] else 0,
                    rec["firstLevel"],
                    rec["minLevel"],
                    rec["maxLevel"],
                    rec["firstZone"],
                    rec["equippedSec"],
                    rec["killsWith"],
                    ts_to_iso(rec["firstSeenAt"]),
                ),
            )
            counts["gear_catalog"] += 1

    for idx, gh in enumerate(_as_list(char_data.get("gearHistory")), start=1):
        conn.execute(
            """
            INSERT INTO gear_history (
                char_guid, source_id, occurred_at, level, zone_name, slot_name,
                item_id, name, quality, equip_type, prev_name, prev_sec
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO NOTHING
            """,
            (
                char_guid,
                int(gh.get("id") or idx),
                ts_to_iso(gh.get("occurredAt")),
                int(gh.get("level") or 1),
                str(gh.get("zone") or ""),
                str(gh.get("slotName") or ""),
                int(gh.get("itemId") or 0),
                str(gh.get("name") or ""),
                int(gh.get("quality") or 1),
                str(gh.get("equipType") or ""),
                str(gh.get("prevName") or ""),
                int(gh.get("prevSec") or 0),
            ),
        )
        counts["gear_history"] += 1

    sp = char_data.get("serverProfile")
    if isinstance(sp, dict) and sp:
        pvp = sp.get("pvp") if isinstance(sp.get("pvp"), dict) else {}
        conn.execute(
            """
            INSERT INTO server_profile (
                char_guid, completed_quests_total, lifetime_hk, pvp_rank_number, pvp_rank_name, profile_json, updated_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid) DO UPDATE SET
                completed_quests_total = MAX(server_profile.completed_quests_total, excluded.completed_quests_total),
                lifetime_hk = MAX(server_profile.lifetime_hk, excluded.lifetime_hk),
                pvp_rank_number = MAX(server_profile.pvp_rank_number, excluded.pvp_rank_number),
                pvp_rank_name = COALESCE(NULLIF(excluded.pvp_rank_name, ''), server_profile.pvp_rank_name),
                profile_json = excluded.profile_json,
                updated_at = excluded.updated_at
            """,
            (
                char_guid,
                int(sp.get("completedQuestsTotal") or 0),
                int(pvp.get("lifetimeHK") or 0),
                int(pvp.get("rankNumber") or 0),
                str(pvp.get("rankName") or ""),
                json.dumps(sp, ensure_ascii=False),
                ts_to_iso(sp.get("updatedAt")),
            ),
        )

    return counts
