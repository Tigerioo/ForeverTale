"""SQLite storage layer for Azeroth Chronicle."""

from __future__ import annotations

import json
import sqlite3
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


def upsert_character_bundle(
    conn: sqlite3.Connection,
    char_guid: str,
    char_data: dict[str, Any],
    screenshot_matcher: Any | None = None,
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

    for idx, zs in enumerate(_as_list(char_data.get("zoneSessions")), start=1):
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
                int(zs.get("id") or idx),
                str(zs.get("sessionId") or ""),
                int(zs.get("level") or 1),
                int(zs.get("mapId") or 0),
                str(zs.get("zone") or "未知区域"),
                str(zs.get("subzone") or ""),
                ts_to_iso(zs.get("enteredAt")),
                ts_to_iso(zs.get("leftAt")),
                int(zs.get("activeSeconds") or 0),
            ),
        )
        counts["zones"] += 1

    for idx, qe in enumerate(_as_list(char_data.get("questEvents")), start=1):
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
                int(qe.get("id") or idx),
                int(qe.get("questId") or 0),
                str(qe.get("title") or "未知任务"),
                int(qe.get("level") or 1),
                int(qe.get("mapId") or 0),
                str(qe.get("zone") or ""),
                ts_to_iso(qe.get("acceptedAt")),
                ts_to_iso(qe.get("turnedInAt")),
                int(qe.get("xpReward") or 0),
                int(qe.get("copperReward") or 0),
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

    for idx, dr in enumerate(_as_list(char_data.get("deathRecords")), start=1):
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
                int(dr.get("id") or idx),
                int(dr.get("level") or 1),
                int(dr.get("mapId") or 0),
                str(dr.get("zone") or ""),
                str(dr.get("subzone") or ""),
                ts_to_iso(dr.get("diedAt")),
                str(dr.get("killerName") or "未知敌人"),
                str(dr.get("killingSpell") or ""),
                int(dr.get("damageAmount") or 0),
            ),
        )
        counts["deaths"] += 1

    for idx, gl in enumerate(_as_list(char_data.get("goldLedger")), start=1):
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
                int(gl.get("id") or idx),
                int(gl.get("level") or 1),
                int(gl.get("mapId") or 0),
                str(gl.get("zone") or ""),
                ts_to_iso(gl.get("recordedAt")),
                int(gl.get("deltaCopper") or 0),
                int(gl.get("balanceCopper") or 0),
                str(gl.get("category") or "other"),
            ),
        )
        counts["gold_rows"] += 1

    for idx, ms in enumerate(_as_list(char_data.get("milestones")), start=1):
        occ_raw = ms.get("occurredAt")
        shot = screenshot_matcher(occ_raw) if screenshot_matcher else ""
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
                int(ms.get("id") or idx),
                int(ms.get("level") or 1),
                ts_to_iso(occ_raw),
                str(ms.get("type") or "custom"),
                str(ms.get("title") or ""),
                int(ms.get("mapId") or 0),
                str(ms.get("zone") or ""),
                str(ms.get("subzone") or ""),
                json.dumps(ms.get("detail") or {}, ensure_ascii=False),
                shot or str(ms.get("screenshotPath") or ""),
            ),
        )
        counts["milestones"] += 1

    party_map = char_data.get("partyTime") or {}
    if isinstance(party_map, dict):
        for companion_name, info in party_map.items():
            if not isinstance(info, dict):
                continue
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
                    str(info.get("className") or ""),
                    int(info.get("seconds") or 0),
                    ts_to_iso(info.get("lastSeen")),
                ),
            )
            counts["companions"] += 1

    for idx, fl in enumerate(_as_list(char_data.get("flightRecords")), start=1):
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
                int(fl.get("id") or idx),
                int(fl.get("level") or 1),
                ts_to_iso(fl.get("startedAt")),
                ts_to_iso(fl.get("landedAt")),
                int(fl.get("durationSec") or 0),
                int(fl.get("fromMapId") or 0),
                str(fl.get("fromZone") or "未知起点"),
                str(fl.get("fromSubzone") or ""),
                int(fl.get("toMapId") or 0),
                str(fl.get("toZone") or "未知终点"),
                str(fl.get("toSubzone") or ""),
                int(fl.get("costCopper") or 0),
            ),
        )
        counts["flights"] += 1

    for lc in _as_list(char_data.get("legacySnapshot")):
        aid = int(lc.get("id") or 0)
        if aid <= 0:
            continue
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
                cur_val = excluded.cur_val,
                max_val = excluded.max_val,
                pct = MAX(legacy_challenges.pct, excluded.pct),
                is_explore = excluded.is_explore,
                zone_key = excluded.zone_key,
                missing_json = excluded.missing_json,
                earned_date = COALESCE(NULLIF(excluded.earned_date, ''), legacy_challenges.earned_date)
            """,
            (
                char_guid,
                aid,
                str(lc.get("catName") or "传承挑战"),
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
        for k_item, rec in gear_cat.items():
            if not isinstance(rec, dict):
                continue
            iid = int(rec.get("itemId") or k_item or 0)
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
                    str(rec.get("name") or f"装备 #{iid}"),
                    int(rec.get("quality") or 1),
                    int(rec.get("itemLevel") or 0),
                    str(rec.get("slotName") or ""),
                    str(rec.get("equipType") or ""),
                    1 if rec.get("isWeapon") else 0,
                    int(rec.get("firstLevel") or 1),
                    int(rec.get("minLevel") or rec.get("firstLevel") or 1),
                    int(rec.get("maxLevel") or rec.get("firstLevel") or 1),
                    str(rec.get("firstZone") or ""),
                    int(rec.get("equippedSec") or 0),
                    int(rec.get("killsWith") or 0),
                    ts_to_iso(rec.get("firstSeenAt")),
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
