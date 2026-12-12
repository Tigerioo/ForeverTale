"""SQLite storage layer for ForeverTale (Azeroth Chronicle)."""

from __future__ import annotations

import json
import sqlite3
import zlib
from collections import defaultdict, deque
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from . import career_stats, gold
from .saved_variables import MAX_UNIX_SECONDS, identify_legacy_notes, note_key

DEFAULT_DB_PATH = Path.home() / ".azeroth-chronicle" / "chronicle.db"

SESSION_SCHEMA = """
CREATE TABLE IF NOT EXISTS sessions (
    session_id TEXT NOT NULL,
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    login_at TEXT NOT NULL,
    logout_at TEXT NOT NULL,
    active_seconds INTEGER DEFAULT 0,
    afk_seconds INTEGER DEFAULT 0,
    xp_gained INTEGER DEFAULT 0,
    copper_delta INTEGER DEFAULT 0,
    start_level INTEGER DEFAULT 1,
    end_level INTEGER DEFAULT 1,
    PRIMARY KEY (char_guid, session_id)
)
"""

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
    gold_unverified INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS character_sources (
    char_guid TEXT PRIMARY KEY REFERENCES characters(char_guid),
    source_kind TEXT NOT NULL,
    schema_version INTEGER,
    addon_version TEXT,
    source_sha256 TEXT NOT NULL,
    observed_at TEXT NOT NULL,
    imported_at TEXT NOT NULL
);

""" + SESSION_SCHEMA + """;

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
    rival_source TEXT NOT NULL DEFAULT '',
    rival_key TEXT NOT NULL DEFAULT '',
    rival_updated_at INTEGER NOT NULL DEFAULT 0,
    rival_removed INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

-- One old category can generate both a positive and a negative ledger row.
-- Its record count belongs to the whole bucket and cannot be inferred from either.
CREATE TABLE IF NOT EXISTS gold_rollup_counts (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid) ON DELETE CASCADE,
    category TEXT NOT NULL,
    entry_count INTEGER NOT NULL,
    PRIMARY KEY (char_guid, category)
);

-- A zero level records a known balance without inferring the player's level.
-- This survives replacement of the recent ledger after in-game compaction.
CREATE TABLE IF NOT EXISTS gold_balance_peaks (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid) ON DELETE CASCADE,
    level INTEGER NOT NULL,
    copper INTEGER NOT NULL,
    observed_at INTEGER NOT NULL,
    PRIMARY KEY (char_guid, level)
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
    balance_known INTEGER NOT NULL DEFAULT 0,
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

CREATE TABLE IF NOT EXISTS note_revisions (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    note_key TEXT NOT NULL,
    source_id INTEGER,
    edited_at INTEGER NOT NULL DEFAULT 0,
    deleted_at INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (char_guid, note_key),
    UNIQUE (char_guid, source_id)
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
    last_seen_at TEXT NOT NULL DEFAULT '',
    slot_id INTEGER DEFAULT 0,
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
    slot_id INTEGER DEFAULT 0,
    prev_item_id INTEGER,
    item_level INTEGER DEFAULT 0,
    unequipped INTEGER NOT NULL DEFAULT 0,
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

CREATE TABLE IF NOT EXISTS career_stats (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    metric TEXT NOT NULL,
    official INTEGER,
    tracked INTEGER,
    verified_at TEXT NOT NULL DEFAULT '',
    PRIMARY KEY (char_guid, metric)
);

CREATE TABLE IF NOT EXISTS pvp_kills (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    occurred_at TEXT NOT NULL,
    level INTEGER DEFAULT 1,
    is_bg INTEGER NOT NULL DEFAULT 0,
    bg_key TEXT DEFAULT '',
    zone_name TEXT DEFAULT '',
    victim_name TEXT DEFAULT '',
    class_token TEXT DEFAULT '',
    class_name TEXT DEFAULT '',
    victim_level INTEGER DEFAULT 0,
    victim_race TEXT DEFAULT '',
    victim_guild TEXT DEFAULT '',
    honor INTEGER DEFAULT 0,
    source TEXT DEFAULT 'chat',
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS pvp_matches (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    occurred_at TEXT NOT NULL,
    bg_key TEXT DEFAULT '',
    name TEXT DEFAULT '',
    is_arena INTEGER NOT NULL DEFAULT 0,
    won INTEGER,
    elapsed_sec INTEGER DEFAULT 0,
    killing_blows INTEGER DEFAULT 0,
    honorable_kills INTEGER DEFAULT 0,
    deaths INTEGER DEFAULT 0,
    honor INTEGER DEFAULT 0,
    damage INTEGER DEFAULT 0,
    healing INTEGER DEFAULT 0,
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS pvp_duels (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    source_id INTEGER NOT NULL,
    occurred_at TEXT NOT NULL,
    opponent TEXT DEFAULT '',
    class_token TEXT DEFAULT '',
    class_name TEXT DEFAULT '',
    opponent_level INTEGER DEFAULT 0,
    won INTEGER NOT NULL DEFAULT 0,
    zone_name TEXT DEFAULT '',
    PRIMARY KEY (char_guid, source_id)
);

CREATE TABLE IF NOT EXISTS hunter_pets (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    pet_key TEXT NOT NULL,
    name TEXT NOT NULL,
    family TEXT DEFAULT '',
    family_key TEXT DEFAULT '',
    npc_id INTEGER DEFAULT 0,
    level INTEGER DEFAULT 1,
    min_level INTEGER DEFAULT 1,
    max_level INTEGER DEFAULT 1,
    active_sec INTEGER DEFAULT 0,
    kills_together INTEGER DEFAULT 0,
    boss_kills_together INTEGER DEFAULT 0,
    deaths INTEGER DEFAULT 0,
    status TEXT DEFAULT 'stabled',
    tamed_zone TEXT DEFAULT '',
    note TEXT DEFAULT '',
    first_seen_at TEXT NOT NULL,
    last_seen_at TEXT NOT NULL,
    PRIMARY KEY (char_guid, pet_key)
);

CREATE TABLE IF NOT EXISTS stamp_progress (
    char_guid TEXT NOT NULL REFERENCES characters(char_guid),
    stamp_id TEXT NOT NULL,
    tier INTEGER NOT NULL DEFAULT 0,
    equipped INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (char_guid, stamp_id)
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
CREATE INDEX IF NOT EXISTS idx_pvp_kills_char_bg_class ON pvp_kills(char_guid, is_bg, class_token);
CREATE INDEX IF NOT EXISTS idx_pvp_matches_char_time ON pvp_matches(char_guid, occurred_at);
CREATE INDEX IF NOT EXISTS idx_pvp_duels_char_time ON pvp_duels(char_guid, occurred_at);
"""


def ts_to_iso(ts: int | float | str | None) -> str:
    """Convert Unix epoch seconds (or ISO string) to UTC ISO-8601 string."""
    if ts is None or ts == 0:
        return ""
    if isinstance(ts, str):
        return ts
    if not 0 < ts <= MAX_UNIX_SECONDS:
        return ""
    return datetime.fromtimestamp(float(ts), tz=timezone.utc).isoformat()


def get_connection(db_path: Path | str = DEFAULT_DB_PATH) -> sqlite3.Connection:
    path = Path(db_path)
    path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(path))
    conn.execute("PRAGMA foreign_keys = ON")
    conn.row_factory = sqlite3.Row
    return conn


def init_db(db_path: Path | str = DEFAULT_DB_PATH) -> Path:
    path = Path(db_path)
    with get_connection(path) as conn:
        conn.executescript(SCHEMA_SQL)
        # Original databases used the random, character-local session ID as a
        # global key. Migrate in a single transaction, preserving existing rows.
        if any(r["name"] == "char_guid" and not r["pk"] for r in conn.execute("PRAGMA table_info(sessions)")):
            conn.execute("BEGIN IMMEDIATE")
            conn.execute("ALTER TABLE sessions RENAME TO old_sessions")
            conn.execute(SESSION_SCHEMA)
            conn.execute("INSERT INTO sessions SELECT * FROM old_sessions")
            conn.execute("DROP TABLE old_sessions")
            # Recognize the original demo only by its full signature, never its display name alone.
            conn.execute("""
                INSERT OR IGNORE INTO character_sources
                  (char_guid, source_kind, source_sha256, observed_at, imported_at)
                SELECT char_guid, 'demo', '', '', updated_at FROM characters
                WHERE char_guid = 'Player-Forever-0001' AND name = '艾尔文之光'
                  AND realm = '无限一区 · 铁炉堡'
                  AND EXISTS (SELECT 1 FROM sessions WHERE sessions.char_guid = characters.char_guid
                              AND session_id = 'demo-session-60')
            """)
        if not any(r["name"] == "rival_updated_at" for r in conn.execute("PRAGMA table_info(death_records)")):
            if not conn.in_transaction:
                conn.execute("BEGIN IMMEDIATE")
            conn.execute("ALTER TABLE death_records ADD COLUMN rival_source TEXT NOT NULL DEFAULT ''")
            conn.execute("ALTER TABLE death_records ADD COLUMN rival_key TEXT NOT NULL DEFAULT ''")
            conn.execute("ALTER TABLE death_records ADD COLUMN rival_updated_at INTEGER NOT NULL DEFAULT 0")
            conn.execute("ALTER TABLE death_records ADD COLUMN rival_removed INTEGER NOT NULL DEFAULT 0")
            # The previous importer supplied this label for every missing name.
            conn.execute("UPDATE death_records SET killer_name = '' WHERE killer_name = '未知敌人'")
            # Older versions matched on name, so enriching one event could
            # leave a second, unnamed copy. Never collapse undated legacy rows.
            conn.execute("""
                DELETE FROM death_records WHERE rowid IN (
                    SELECT rowid FROM (
                        SELECT rowid, killer_name, MAX(killer_name != '') OVER (
                            PARTITION BY char_guid, died_at, map_id, level
                        ) AS has_name FROM death_records WHERE died_at != ''
                    ) WHERE killer_name = '' AND has_name = 1
                )
            """)
        for table, fields in (
            ("characters", {"gold_unverified": "INTEGER NOT NULL DEFAULT 0"}),
            ("gold_ledger", {"balance_known": "INTEGER NOT NULL DEFAULT 0"}),
            ("gear_catalog", {"last_seen_at": "TEXT NOT NULL DEFAULT ''", "slot_id": "INTEGER DEFAULT 0"}),
            ("gear_history", {"slot_id": "INTEGER DEFAULT 0", "prev_item_id": "INTEGER",
                              "item_level": "INTEGER DEFAULT 0", "unequipped": "INTEGER NOT NULL DEFAULT 0"}),
        ):
            existing = {r["name"] for r in conn.execute(f"PRAGMA table_info({table})")}
            if not existing.issuperset(fields):
                if not conn.in_transaction:
                    conn.execute("BEGIN IMMEDIATE")
                existing = {r["name"] for r in conn.execute(f"PRAGMA table_info({table})")}
                for name, definition in fields.items():
                    if name not in existing:
                        conn.execute(f"ALTER TABLE {table} ADD COLUMN {name} {definition}")
                        if name == "balance_known":
                            # Previous databases stored a zero for both missing
                            # and confirmed zero balances. Import only positives.
                            conn.execute("UPDATE gold_ledger SET balance_known = 1 WHERE source_id > 0 AND balance_copper > 0")
                            conn.execute("""
                                INSERT OR IGNORE INTO gold_balance_peaks
                                SELECT char_guid, 0, last_money_copper, 0 FROM characters WHERE last_money_copper > 0
                            """)
                            conn.execute("""
                                INSERT OR IGNORE INTO gold_balance_peaks
                                SELECT char_guid, level, balance_copper, COALESCE(CAST(strftime('%s', recorded_at) AS INTEGER), 0)
                                FROM gold_ledger WHERE balance_known AND level > 0
                                ORDER BY balance_copper DESC, recorded_at = '', recorded_at
                            """)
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
    balance = gold.ledger_balance(gl)
    category = _pick_field(gl, "category", "c", default="other")
    zone = _pick_field(gl, "zone", "z", default="")
    level = _pick_field(gl, "level", "l", default=0)
    map_id = _pick_field(gl, "mapId", "m", default=0)
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "recordedAt": int(ts or 0),
        "deltaCopper": int(delta or 0),
        "balanceCopper": int(balance or 0),
        "category": str(category or "other"),
        "zone": str(zone or ""),
        "level": int(level or 0),
        "mapId": int(map_id or 0),
    }


def gold_history(char: dict[str, Any]) -> list[dict[str, Any]]:
    """Apply the same evidence rule as AC.GoldHistory, retaining real same-second trades."""
    rows = sorted(_as_list(char.get("goldLedger")), key=lambda r: extract_gold_row(r)["recordedAt"])
    result = []
    for raw in rows:
        if len(result) >= 2:
            prev = result[-1]
            row = extract_gold_row(raw)
            previous = extract_gold_row(prev)
            before = gold.ledger_balance(result[-2])
            if (row["recordedAt"] and row["deltaCopper"] and before is not None
                    and gold.ledger_balance(raw) == gold.ledger_balance(prev) == before + row["deltaCopper"]
                    and all(row[k] == previous[k] for k in ("recordedAt", "category", "deltaCopper", "level", "zone"))
                    and (raw.get("qid") or raw.get("questId")) == (prev.get("qid") or prev.get("questId"))
                    and (not row["mapId"] or not previous["mapId"] or row["mapId"] == previous["mapId"])):
                if row["mapId"] and not previous["mapId"]:
                    result[-1] = raw
                continue
        result.append(raw)
    return result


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
    name = str(_pick_field(dr, "killerName", "k", default="") or "").strip()
    if name in ("未知敌人", "环境 / 未知敌人", "未知目标", "Unknown", "Unknown Enemy"):
        name = ""
    source = str(dr.get("rivalSource") or "")
    key = str(dr.get("rivalKey") or name).lower() if source in ("player", "manual") and name else ""
    return {
        "id": int(raw_id) if raw_id is not None and int(raw_id) > 0 else 0,
        "level": int(_pick_field(dr, "level", "l", default=1) or 1),
        "mapId": int(_pick_field(dr, "mapId", "m", default=0) or 0),
        "zone": zone,
        "subzone": subzone,
        "diedAt": int(_pick_field(dr, "diedAt", "t", default=0) or 0),
        "killerName": name,
        "rivalSource": source,
        "rivalKey": key,
        "rivalUpdatedAt": int(dr.get("rivalUpdatedAt") or 0),
        "rivalRemoved": dr.get("rivalRemoved") is True,
        "killingSpell": str(_pick_field(dr, "killingSpell", "sp", default="") or ""),
        "damageAmount": int(_pick_field(dr, "damageAmount", "dm", default=0) or 0),
    }


def death_revision(row: dict[str, Any]) -> tuple:
    """Compare normalized attributions. A same-second removal or undo wins a tie."""
    updated = row["rivalUpdatedAt"]
    source = row["rivalSource"]
    undo = updated > 0 and source not in ("manual", "player")
    return updated, row["rivalRemoved"], undo, bool(source), bool(row["killerName"])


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
    # Missing history is not proof that the character acquired an item at Lv.1.
    first_lv = int(_pick_field(rec, "firstLevel", "fl", default=0) or 0)
    min_lv = int(_pick_field(rec, "minLevel", "mn", default=first_lv) or first_lv)
    max_lv = int(_pick_field(rec, "maxLevel", "ml", default=min_lv) or min_lv)
    return {
        "itemId": iid,
        "name": str(_pick_field(rec, "name", "n", default=f"装备 #{iid}") or f"装备 #{iid}"),
        "quality": int(_pick_field(rec, "quality", "q", default=1)),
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
        "topIncome",
        "unverified",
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


class _EventIds:
    """Reconcile archived events when a merge renumbers IDs or a log rotates.

    Source IDs can collide across devices. Match by stable event fields first,
    and consume each match once so legitimate same-second repeats survive.
    The table and column names below are fixed by the caller, never Lua data.
    """

    def __init__(self, conn: sqlite3.Connection, guid: str, table: str, columns: str) -> None:
        self._ids: dict[tuple[Any, ...], deque[int]] = defaultdict(deque)
        self._used: set[int] = set()
        for row in conn.execute(
            f"SELECT source_id, {columns} FROM {table} WHERE char_guid = ? AND source_id > 0 ORDER BY source_id",
            (guid,),
        ):
            self._ids[row[1:]].append(row[0])
            self._used.add(row[0])

    def claim(self, preferred: int, *key: Any) -> int:
        matches = self._ids.get(key)
        if matches:
            return matches.popleft()
        if preferred <= 0 or preferred in self._used:
            preferred = 1_000_000_000 + _stable_hash_int(repr(key), 1_000_000_000)
            while preferred in self._used:
                preferred += 1
        self._used.add(preferred)
        return preferred

    def remaining(self, *key: Any) -> tuple[int, ...]:
        return tuple(self._ids.get(key, ()))


def _pre_revision_note_id(conn: sqlite3.Connection, guid: str, key: str) -> int | None:
    """Match pre-upgrade SQLite rows, including the original compact-note hash."""
    ts, original_id = map(int, key.split(":"))
    rows = conn.execute(
        """SELECT source_id, title, level FROM milestones WHERE char_guid = ?
           AND occurred_at = ? AND milestone_type = 'custom_note'
           AND NOT EXISTS (SELECT 1 FROM note_revisions r
               WHERE r.char_guid = milestones.char_guid AND r.source_id = milestones.source_id)""",
        (guid, ts_to_iso(ts)),
    )
    matches = []
    for row in rows:
        expected = original_id
        if not expected:
            fp = ("custom_note", ts, row["title"], row["level"])
            expected = 1_000_000_000 + _stable_hash_int(f"ms|{fp}|0", 1_000_000_000)
        if row["source_id"] == expected:
            matches.append(expected)
    return matches[0] if len(matches) == 1 else None


def _apply_note_deletions(conn: sqlite3.Connection, guid: str, deleted: dict[str, int]) -> None:
    """Keep only a deletion marker so a later offline sync cannot resurrect the note."""
    for key, deleted_at in deleted.items():
        ts = int(key.split(":")[0])
        revision = conn.execute(
            "SELECT source_id FROM note_revisions WHERE char_guid = ? AND note_key = ?", (guid, key),
        ).fetchone()
        source_id = revision["source_id"] if revision else _pre_revision_note_id(conn, guid, key)
        if source_id:
            conn.execute(
                """DELETE FROM milestones WHERE char_guid = ? AND source_id = ?
                   AND occurred_at = ? AND milestone_type = 'custom_note'""",
                (guid, source_id, ts_to_iso(ts)),
            )
        conn.execute(
            """INSERT INTO note_revisions (char_guid, note_key, deleted_at) VALUES (?, ?, ?)
               ON CONFLICT(char_guid, note_key) DO UPDATE SET
                   source_id = NULL, deleted_at = MAX(note_revisions.deleted_at, excluded.deleted_at)""",
            (guid, key, deleted_at),
        )


def _claim_note(
    conn: sqlite3.Connection, guid: str, ids: _EventIds, key: str, display_id: int, edited_at: int,
) -> int | None:
    revision = conn.execute(
        "SELECT * FROM note_revisions WHERE char_guid = ? AND note_key = ?", (guid, key),
    ).fetchone()
    if revision:
        if revision["deleted_at"] or revision["edited_at"] > edited_at:
            return None
        source_id = revision["source_id"]
    else:
        source_id = _pre_revision_note_id(conn, guid, key) or ids.claim(display_id, key)
    conn.execute(
        """INSERT INTO note_revisions (char_guid, note_key, source_id, edited_at) VALUES (?, ?, ?, ?)
           ON CONFLICT(char_guid, note_key) DO UPDATE SET edited_at = excluded.edited_at""",
        (guid, key, source_id, edited_at),
    )
    return source_id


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
            name = COALESCE(NULLIF(excluded.name, 'Unknown'), characters.name),
            realm = COALESCE(NULLIF(excluded.realm, 'Unknown'), characters.realm),
            faction = COALESCE(NULLIF(excluded.faction, ''), characters.faction),
            race = COALESCE(NULLIF(excluded.race, ''), characters.race),
            class_token = COALESCE(NULLIF(excluded.class_token, ''), characters.class_token),
            class_name = COALESCE(NULLIF(excluded.class_name, ''), characters.class_name),
            game_flavor = COALESCE(NULLIF(excluded.game_flavor, ''), characters.game_flavor),
            current_level = MAX(characters.current_level, excluded.current_level),
            total_played_sec = MAX(characters.total_played_sec, excluded.total_played_sec),
            level_played_sec = CASE WHEN ? THEN excluded.level_played_sec ELSE characters.level_played_sec END,
            last_money_copper = CASE WHEN ? THEN excluded.last_money_copper ELSE characters.last_money_copper END,
            created_at = COALESCE(NULLIF(characters.created_at, ''), excluded.created_at),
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
            str(meta.get("flavor") or ""),
            int(summary.get("currentLevel") or 1),
            int(summary.get("totalPlayedSec") or 0),
            int(summary.get("levelPlayedSec") or 0),
            int(summary.get("lastMoney") or 0),
            ts_to_iso(meta.get("createdAt")),
            now_iso,
            summary.get("levelPlayedSec") is not None,
            summary.get("lastMoney") is not None,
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
        "pvp_kills": 0,
        "pvp_matches": 0,
        "pvp_duels": 0,
        "hunter_pets": 0,
        "stamps": 0,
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
            ON CONFLICT(char_guid, session_id) DO UPDATE SET
                logout_at = MAX(sessions.logout_at, excluded.logout_at),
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
        if int(lv.get("level") or 0) <= 0:
            continue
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
                reached_at = excluded.reached_at,
                map_id = COALESCE(NULLIF(excluded.map_id, 0), level_history.map_id),
                zone_name = COALESCE(NULLIF(excluded.zone_name, ''), level_history.zone_name),
                subzone_name = COALESCE(NULLIF(excluded.subzone_name, ''), level_history.subzone_name),
                level_played_sec = COALESCE(NULLIF(excluded.level_played_sec, 0), level_history.level_played_sec),
                total_played_sec = COALESCE(NULLIF(excluded.total_played_sec, 0), level_history.total_played_sec),
                trigger_source = COALESCE(NULLIF(excluded.trigger_source, ''), level_history.trigger_source),
                screenshot_path = COALESCE(NULLIF(excluded.screenshot_path, ''), level_history.screenshot_path)
            WHERE level_history.reached_at = '' OR
                  (excluded.reached_at != '' AND excluded.reached_at <= level_history.reached_at)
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

    zone_name_to_map_id: dict[str, int] = {}
    zone_ids = _EventIds(conn, char_guid, "zone_sessions", "session_id, map_id, entered_at, zone_name, level")
    for raw_zs in _as_list(char_data.get("zoneSessions")):
        zs = extract_zone_session_row(raw_zs)
        if zs["mapId"] > 0 and zs["zone"]:
            zone_name_to_map_id.setdefault(zs["zone"], zs["mapId"])
        src_id = zone_ids.claim(zs["id"], zs["sessionId"], zs["mapId"], ts_to_iso(zs["enteredAt"]), zs["zone"], zs["level"])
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

    quest_ids = _EventIds(conn, char_guid, "quest_events", "quest_id, turned_in_at, quest_title")
    for raw_qe in _as_list(char_data.get("questEvents")):
        qe = extract_quest_event_row(raw_qe)
        src_id = quest_ids.claim(qe["id"], qe["questId"], ts_to_iso(qe["turnedInAt"]), qe["title"])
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

    # A name is editable. Multiple versions of a death must reuse one storage
    # ID even if an older client copied the row twice or renumbered the log.
    death_ids = _EventIds(
        conn, char_guid, "death_records",
        "died_at, map_id, level, CASE WHEN died_at = '' THEN killer_name ELSE '' END",
    )
    death_rows: dict[tuple, dict[str, Any]] = {}
    for raw_dr in _as_list(char_data.get("deathRecords")):
        dr = extract_death_record_row(raw_dr)
        key = (ts_to_iso(dr["diedAt"]), dr["mapId"], dr["level"], "" if dr["diedAt"] else dr["killerName"])
        if not dr["diedAt"]:
            key += (len(death_rows),)  # Undated legacy entries are not identifiable.
        if key not in death_rows or death_revision(dr) >= death_revision(death_rows[key]):
            death_rows[key] = dr
    for key, dr in death_rows.items():
        src_id = death_ids.claim(dr["id"], *key[:4])
        previous = conn.execute(
            """SELECT killer_name AS killerName, rival_source AS rivalSource,
                      rival_updated_at AS rivalUpdatedAt, rival_removed AS rivalRemoved
               FROM death_records WHERE char_guid = ? AND source_id = ?""",
            (char_guid, src_id),
        ).fetchone()
        if previous and death_revision(dict(previous)) > death_revision(dr):
            continue
        if dr["diedAt"] and dr["rivalUpdatedAt"]:
            # An old importer could archive both spellings under separate IDs.
            # Only an explicit revision resolves conflicting pre-upgrade names.
            for stale_id in death_ids.remaining(*key):
                conn.execute(
                    """DELETE FROM death_records WHERE char_guid = ? AND source_id = ?
                       AND rival_updated_at = 0 AND rival_source = ''""",
                    (char_guid, stale_id),
                )
        conn.execute(
            """
            INSERT INTO death_records (
                char_guid, source_id, level, map_id, zone_name, subzone_name,
                died_at, killer_name, killing_spell, damage_amount,
                rival_source, rival_key, rival_updated_at, rival_removed
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                killer_name = excluded.killer_name, rival_source = excluded.rival_source,
                rival_key = excluded.rival_key, rival_updated_at = excluded.rival_updated_at,
                rival_removed = excluded.rival_removed,
                killing_spell = COALESCE(NULLIF(excluded.killing_spell, ''), death_records.killing_spell),
                damage_amount = COALESCE(NULLIF(excluded.damage_amount, 0), death_records.damage_amount)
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
                dr["rivalSource"],
                dr["rivalKey"],
                dr["rivalUpdatedAt"],
                dr["rivalRemoved"],
            ),
        )
        counts["deaths"] += 1

    peaks: dict[int, gold.Balance] = {}
    for obs in gold.observations(char_data):
        if obs.level not in peaks or obs.rank() > peaks[obs.level].rank():
            peaks[obs.level] = obs
    conn.executemany(
        """INSERT INTO gold_balance_peaks (char_guid, level, copper, observed_at) VALUES (?, ?, ?, ?)
           ON CONFLICT(char_guid, level) DO UPDATE SET copper = excluded.copper, observed_at = excluded.observed_at
           WHERE excluded.copper > gold_balance_peaks.copper
             OR (excluded.copper = gold_balance_peaks.copper AND excluded.observed_at > 0
                 AND (gold_balance_peaks.observed_at = 0 OR excluded.observed_at < gold_balance_peaks.observed_at))""",
        [(char_guid, p.level, p.copper, p.at) for p in peaks.values()],
    )
    rolled_gold_raw = gold.rollup(char_data)
    cutoff = _pick_field(rolled_gold_raw, "cutoffTs", "beforeTs", "lastTs", default=0) or 0
    uncertain_gold = bool(rolled_gold_raw.get("unverified") or (
        not cutoff and extract_rolled_up_gold_categories(rolled_gold_raw)
    ))
    samples = set()
    gold_ids = _EventIds(conn, char_guid, "gold_ledger", "recorded_at, category, delta_copper")
    for raw_gl in gold_history(char_data):
        gl = extract_gold_row(raw_gl)
        if gl["recordedAt"] < cutoff:
            uncertain_gold = True
        if gl["deltaCopper"] < 0 and gl["recordedAt"]:
            samples.add((gl["recordedAt"], gl["category"], -gl["deltaCopper"], gl["level"], gl["zone"]))
        src_id = gold_ids.claim(gl["id"], ts_to_iso(gl["recordedAt"]), gl["category"], gl["deltaCopper"])
        conn.execute(
            """
            INSERT INTO gold_ledger (
                char_guid, source_id, level, map_id, zone_name, recorded_at,
                delta_copper, balance_copper, category, balance_known
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                balance_copper = excluded.balance_copper, balance_known = 1
            WHERE excluded.balance_known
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
                gold.ledger_balance(raw_gl) is not None,
            ),
        )
        counts["gold_rows"] += 1

    # Schema v8 lossless gold ledger rollup (char_data.rolledUpGold or summary.rolledUpGold)
    if isinstance(rolled_gold_raw, dict) and rolled_gold_raw:
        cutoff_ts = cutoff or _pick_field(rolled_gold_raw, "updatedAt", "lastRolledAt", default=0)
        buckets = _pick_field(rolled_gold_raw, "byCat", "byCategory", "categories", "buckets", default=rolled_gold_raw)
        categories = extract_rolled_up_gold_categories(rolled_gold_raw)
        # Partial legacy breakdowns can omit amounts still present in the
        # archive total. Keep the difference out of individual transactions.
        for i, aliases in enumerate((("totalIn", "totalIncome", "income"), ("totalOut", "totalExpense", "expense"))):
            declared = _pick_field(rolled_gold_raw, *aliases)
            if declared is None:
                continue
            difference = abs(int(declared)) - sum(pair[i] for pair in categories.values())
            if difference:
                uncertain_gold = True
            if difference > 0:
                inc, exp = categories.get("rollup", (0, 0))
                categories["rollup"] = (inc, exp + difference) if i else (inc + difference, exp)
        for cat, (inc_c, exp_c) in categories.items():
            bucket = buckets.get(cat) if isinstance(buckets, dict) else None
            if isinstance(bucket, (int, float)) or (
                isinstance(bucket, dict) and "net" in bucket
                and not any(k in bucket for k in ("inc", "income", "in", "incomeCopper", "totalIncome", "totalIn",
                                                    "exp", "expense", "out", "expenseCopper", "totalExpense", "totalOut"))
            ):
                uncertain_gold = True
            entries = _pick_field(bucket, "cnt", "count") if isinstance(bucket, dict) else None
            if type(entries) is int and entries > 0:
                conn.execute(
                    """INSERT INTO gold_rollup_counts (char_guid, category, entry_count) VALUES (?, ?, ?)
                       ON CONFLICT(char_guid, category) DO UPDATE SET entry_count = excluded.entry_count""",
                    (char_guid, cat, entries),
                )
            else:
                conn.execute("DELETE FROM gold_rollup_counts WHERE char_guid = ? AND category = ?", (char_guid, cat))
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
        for te in extract_rolled_up_top_expenses(rolled_gold_raw):
            fp = (te["recordedAt"], te["category"], te["amount"], te["level"], te["zone"])
            if fp in samples and te["recordedAt"]:
                # These are ranked examples already counted in the buckets.
                # Avoid filling all five places with a repeated old sample.
                uncertain_gold = True
                continue
            samples.add(fp)
            te_src_id = -(20_000_000 + _stable_hash_int(f"te|{fp}", 10_000_000))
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

    conn.execute("UPDATE characters SET gold_unverified = ? WHERE char_guid = ?",
                 (uncertain_gold, char_guid))
    _apply_note_deletions(conn, char_guid, char_data.get("deletedNotes") or {})
    ms_ids = _EventIds(conn, char_guid, "milestones", "milestone_type, occurred_at, title")
    for raw_ms in identify_legacy_notes(_as_list(char_data.get("milestones")), char_data.get("nextEventId", 1)):
        ms = extract_milestone_row(raw_ms)
        occ_raw = ms["occurredAt"]
        shot = screenshot_matcher(occ_raw) if screenshot_matcher else ""
        key = note_key(raw_ms)
        if key:
            src_id = _claim_note(conn, char_guid, ms_ids, key, ms["id"], int(raw_ms.get("editedAt") or 0))
            if src_id is None:
                continue
        else:
            src_id = ms_ids.claim(ms["id"], ms["type"], ts_to_iso(occ_raw), ms["title"])
        conn.execute(
            """
            INSERT INTO milestones (
                char_guid, source_id, level, occurred_at, milestone_type, title,
                map_id, zone_name, subzone_name, detail_json, screenshot_path
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                title = excluded.title,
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

    fl_ids = _EventIds(conn, char_guid, "flight_records", "started_at, from_zone, to_zone")
    for raw_fl in _as_list(char_data.get("flightRecords")):
        fl = extract_flight_record_row(raw_fl)
        src_id = fl_ids.claim(fl["id"], ts_to_iso(fl["startedAt"]), fl["fromZone"], fl["toZone"])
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

    unlock_ids = _EventIds(conn, char_guid, "legacy_unlocks", "achievement_id, name")
    for lu in _as_list(char_data.get("legacyUnlocks")):
        source_id = unlock_ids.claim(
            int(lu.get("id") or 0), int(lu.get("achievementId") or 0), str(lu.get("name") or ""),
        )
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
                source_id,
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
    if isinstance(gear_cat, (dict, list)):
        for k_item, raw_rec in (gear_cat.items() if isinstance(gear_cat, dict) else enumerate(gear_cat, 1)):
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
                    equipped_sec, kills_with, first_seen_at, last_seen_at, slot_id
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, item_id) DO UPDATE SET
                    name = CASE WHEN excluded.name = '装备 #' || excluded.item_id THEN gear_catalog.name ELSE excluded.name END,
                    quality = COALESCE(excluded.quality, gear_catalog.quality),
                    item_level = MAX(gear_catalog.item_level, excluded.item_level),
                    slot_id = COALESCE(NULLIF(excluded.slot_id, 0), gear_catalog.slot_id),
                    slot_name = COALESCE(NULLIF(excluded.slot_name, ''), gear_catalog.slot_name),
                    equip_type = COALESCE(NULLIF(excluded.equip_type, ''), gear_catalog.equip_type),
                    first_level = CASE WHEN gear_catalog.first_level = 0 THEN excluded.first_level
                                       WHEN excluded.first_level = 0 THEN gear_catalog.first_level
                                       ELSE MIN(gear_catalog.first_level, excluded.first_level) END,
                    min_level = CASE WHEN gear_catalog.min_level = 0 THEN excluded.min_level
                                     WHEN excluded.min_level = 0 THEN gear_catalog.min_level
                                     ELSE MIN(gear_catalog.min_level, excluded.min_level) END,
                    max_level = MAX(gear_catalog.max_level, excluded.max_level),
                    first_zone = CASE WHEN gear_catalog.first_zone = '' OR
                                     (excluded.first_zone != '' AND excluded.first_seen_at != '' AND
                                      (gear_catalog.first_seen_at = '' OR excluded.first_seen_at < gear_catalog.first_seen_at))
                                     THEN excluded.first_zone ELSE gear_catalog.first_zone END,
                    first_seen_at = CASE WHEN gear_catalog.first_seen_at = '' THEN excluded.first_seen_at
                                         WHEN excluded.first_seen_at = '' THEN gear_catalog.first_seen_at
                                         ELSE MIN(gear_catalog.first_seen_at, excluded.first_seen_at) END,
                    last_seen_at = MAX(gear_catalog.last_seen_at, excluded.last_seen_at),
                    equipped_sec = MAX(gear_catalog.equipped_sec, excluded.equipped_sec),
                    kills_with = MAX(gear_catalog.kills_with, excluded.kills_with)
                """,
                (
                    char_guid,
                    iid,
                    rec["name"],
                    _pick_field(raw_rec, "quality", "q"),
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
                    ts_to_iso(rec["lastSeenAt"]),
                    rec["slotId"],
                ),
            )
            counts["gear_catalog"] += 1

    gear_ids = _EventIds(
        conn, char_guid, "gear_history",
        "occurred_at, item_id, slot_id, CASE WHEN slot_id = 0 THEN slot_name ELSE '' END",
    )
    for gh in _as_list(char_data.get("gearHistory")):
        when = ts_to_iso(gh.get("occurredAt") or gh.get("equippedAt"))
        item_id = int(gh.get("itemId") or 0)
        slot, slot_name = int(gh.get("slotId") or 0), str(gh.get("slotName") or "")
        key = (when, item_id, slot, "" if slot else slot_name)
        # Upgrade pre-slot-ID rows in place before allocating any new IDs.
        legacy_key = (when, item_id, 0, slot_name)
        if slot and not gear_ids.remaining(*key) and gear_ids.remaining(*legacy_key):
            key = legacy_key
        source_id = gear_ids.claim(int(gh.get("id") or 0), *key)
        conn.execute(
            """
            INSERT INTO gear_history (
                char_guid, source_id, occurred_at, level, zone_name, slot_name,
                item_id, name, quality, equip_type, prev_name, prev_sec,
                slot_id, prev_item_id, item_level, unequipped
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(char_guid, source_id) DO UPDATE SET
                slot_id = excluded.slot_id,
                prev_item_id = COALESCE(excluded.prev_item_id, gear_history.prev_item_id),
                item_level = MAX(gear_history.item_level, excluded.item_level),
                unequipped = MAX(gear_history.unequipped, excluded.unequipped),
                quality = COALESCE(excluded.quality, gear_history.quality),
                name = COALESCE(NULLIF(excluded.name, ''), gear_history.name)
            """,
            (
                char_guid,
                source_id,
                when,
                int(gh.get("level") or 1),
                str(gh.get("zone") or ""),
                slot_name,
                item_id,
                str(gh.get("name") or ""),
                gh.get("quality"),
                str(gh.get("equipType") or ""),
                str(gh.get("prevName") or ""),
                int(gh.get("prevSec") or 0),
                slot,
                gh.get("prevItemId"),
                int(gh.get("itemLevel") or 0),
                gh.get("unequipped") is True,
            ),
        )
        counts["gear_history"] += 1

    career_stats.ingest_character(conn, char_guid, char_data)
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

    pvp_data = char_data.get("pvpData")
    if isinstance(pvp_data, dict):
        kill_ids = _EventIds(conn, char_guid, "pvp_kills", "occurred_at, is_bg, victim_name, zone_name")
        for krec in _as_list(pvp_data.get("kills")):
            ts_val = int(krec.get("ts") or 0)
            vname = str(krec.get("victimName") or "")
            sid = kill_ids.claim(
                int(krec.get("id") or 0), ts_to_iso(ts_val), int(bool(krec.get("isBg"))), vname, str(krec.get("zone") or ""),
            )
            conn.execute(
                """
                INSERT INTO pvp_kills (
                    char_guid, source_id, occurred_at, level, is_bg, bg_key, zone_name,
                    victim_name, class_token, class_name, victim_level, victim_race,
                    victim_guild, honor, source
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, source_id) DO UPDATE SET
                    class_token = COALESCE(NULLIF(excluded.class_token, ''), pvp_kills.class_token),
                    class_name = COALESCE(NULLIF(excluded.class_name, ''), pvp_kills.class_name),
                    victim_level = MAX(pvp_kills.victim_level, excluded.victim_level),
                    honor = MAX(pvp_kills.honor, excluded.honor)
                """,
                (
                    char_guid,
                    sid,
                    ts_to_iso(ts_val),
                    int(krec.get("level") or 1),
                    1 if krec.get("isBg") else 0,
                    str(krec.get("bgKey") or ""),
                    str(krec.get("zone") or ""),
                    vname,
                    str(krec.get("classToken") or ""),
                    str(krec.get("className") or ""),
                    int(krec.get("victimLevel") or 0),
                    str(krec.get("victimRace") or ""),
                    str(krec.get("victimGuild") or ""),
                    int(krec.get("honor") or 0),
                    str(krec.get("source") or "chat"),
                ),
            )
            counts["pvp_kills"] += 1

        match_ids = _EventIds(conn, char_guid, "pvp_matches", "occurred_at, bg_key, name, elapsed_sec")
        for mrec in _as_list(pvp_data.get("matches")):
            ts_val = int(mrec.get("ts") or 0)
            mname = str(mrec.get("name") or "")
            sid = match_ids.claim(
                int(mrec.get("id") or 0), ts_to_iso(ts_val), str(mrec.get("bgKey") or ""), mname, int(mrec.get("elapsedSec") or 0),
            )
            raw_won = mrec.get("won")
            won_int = None if raw_won is None else (1 if raw_won else 0)
            conn.execute(
                """
                INSERT INTO pvp_matches (
                    char_guid, source_id, occurred_at, bg_key, name, is_arena, won,
                    elapsed_sec, killing_blows, honorable_kills, deaths, honor, damage, healing
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, source_id) DO UPDATE SET
                    won = COALESCE(excluded.won, pvp_matches.won),
                    honor = MAX(pvp_matches.honor, excluded.honor)
                """,
                (
                    char_guid,
                    sid,
                    ts_to_iso(ts_val),
                    str(mrec.get("bgKey") or ""),
                    mname,
                    1 if mrec.get("isArena") else 0,
                    won_int,
                    int(mrec.get("elapsedSec") or 0),
                    int(mrec.get("kb") or 0),
                    int(mrec.get("hk") or 0),
                    int(mrec.get("deaths") or 0),
                    int(mrec.get("honor") or 0),
                    int(mrec.get("damage") or 0),
                    int(mrec.get("healing") or 0),
                ),
            )
            counts["pvp_matches"] += 1

        duel_ids = _EventIds(conn, char_guid, "pvp_duels", "occurred_at, opponent, won")
        for drec in _as_list(pvp_data.get("duels")):
            ts_val = int(drec.get("ts") or 0)
            opp = str(drec.get("opponent") or "")
            sid = duel_ids.claim(
                int(drec.get("id") or 0), ts_to_iso(ts_val), opp, int(bool(drec.get("won"))),
            )
            conn.execute(
                """
                INSERT INTO pvp_duels (
                    char_guid, source_id, occurred_at, opponent, class_token, class_name,
                    opponent_level, won, zone_name
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, source_id) DO NOTHING
                """,
                (
                    char_guid,
                    sid,
                    ts_to_iso(ts_val),
                    opp,
                    str(drec.get("classToken") or ""),
                    str(drec.get("className") or ""),
                    int(drec.get("level") or drec.get("opponentLevel") or 0),
                    1 if drec.get("won") else 0,
                    str(drec.get("zone") or ""),
                ),
            )
            counts["pvp_duels"] += 1

    hp = char_data.get("hunterPets")
    if isinstance(hp, dict) and isinstance(hp.get("roster"), dict):
        for pkey, prec in hp["roster"].items():
            if not isinstance(prec, dict):
                continue
            conn.execute(
                """
                INSERT INTO hunter_pets (
                    char_guid, pet_key, name, family, family_key, npc_id, level,
                    min_level, max_level, active_sec, kills_together, boss_kills_together,
                    deaths, status, tamed_zone, note, first_seen_at, last_seen_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(char_guid, pet_key) DO UPDATE SET
                    name = excluded.name,
                    family = COALESCE(NULLIF(excluded.family, ''), hunter_pets.family),
                    level = MAX(hunter_pets.level, excluded.level),
                    min_level = MIN(hunter_pets.min_level, excluded.min_level),
                    max_level = MAX(hunter_pets.max_level, excluded.max_level),
                    active_sec = MAX(hunter_pets.active_sec, excluded.active_sec),
                    kills_together = MAX(hunter_pets.kills_together, excluded.kills_together),
                    boss_kills_together = MAX(hunter_pets.boss_kills_together, excluded.boss_kills_together),
                    deaths = MAX(hunter_pets.deaths, excluded.deaths),
                    status = excluded.status,
                    note = COALESCE(NULLIF(excluded.note, ''), hunter_pets.note),
                    last_seen_at = MAX(hunter_pets.last_seen_at, excluded.last_seen_at)
                """,
                (
                    char_guid,
                    str(pkey),
                    str(prec.get("name") or pkey),
                    str(prec.get("family") or ""),
                    str(prec.get("familyKey") or ""),
                    int(prec.get("npcId") or 0),
                    int(prec.get("level") or 1),
                    int(prec.get("minLevel") or prec.get("level") or 1),
                    int(prec.get("maxLevel") or prec.get("level") or 1),
                    int(prec.get("activeSec") or 0),
                    int(prec.get("killsTogether") or 0),
                    int(prec.get("bossKillsTogether") or 0),
                    int(prec.get("deaths") or 0),
                    str(prec.get("status") or "stabled"),
                    str(prec.get("tamedZone") or ""),
                    str(prec.get("note") or ""),
                    ts_to_iso(prec.get("firstSeenAt")),
                    ts_to_iso(prec.get("lastSeenAt")),
                ),
            )
            counts["hunter_pets"] += 1

    st_tiers = char_data.get("stampTiers")
    eq_raw = char_data.get("equippedStamps")
    eq_set = set(str(x) for x in eq_raw) if isinstance(eq_raw, list) else set()
    if isinstance(st_tiers, dict):
        for sid, tier in st_tiers.items():
            s_key = str(sid)
            conn.execute(
                """
                INSERT INTO stamp_progress (char_guid, stamp_id, tier, equipped)
                VALUES (?, ?, ?, ?)
                ON CONFLICT(char_guid, stamp_id) DO UPDATE SET
                    tier = MAX(stamp_progress.tier, excluded.tier),
                    equipped = excluded.equipped
                """,
                (char_guid, s_key, int(tier or 0), 1 if s_key in eq_set else 0),
            )
            counts["stamps"] += 1

    return counts
