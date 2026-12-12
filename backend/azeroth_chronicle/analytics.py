"""Growth Companion analytics query engine backed by local SQLite."""

from __future__ import annotations

import json
import re
import sqlite3
from datetime import datetime
from pathlib import Path
from typing import Any

from . import career_stats
from .db import DEFAULT_DB_PATH, get_connection, init_db, ts_to_iso

_FORBIDDEN_SQL_RE = re.compile(
    r"\b(INSERT|UPDATE|DELETE|DROP|ALTER|CREATE|REPLACE|TRUNCATE|ATTACH|DETACH|PRAGMA|VACUUM|REINDEX)\b",
    re.IGNORECASE,
)

CAPITAL_CITY_MAP_IDS: set[int] = {
    1453, 1454, 1455, 1456, 1457, 1458,
    84, 85, 87, 88, 89, 90,
    103, 110, 111, 125, 1947, 1954, 1955,
}

CAPITAL_CITY_NAMES: set[str] = {
    "暴风城", "Stormwind City", "Stormwind",
    "铁炉堡", "Ironforge",
    "达纳苏斯", "Darnassus",
    "奥格瑞玛", "Orgrimmar",
    "幽暗城", "Undercity",
    "雷霆崖", "Thunder Bluff",
    "埃索达", "The Exodar",
    "银月城", "Silvermoon City",
    "沙塔斯城", "Shattrath City",
    "达拉然", "Dalaran",
}


def _is_capital_city(map_id: int | None, zone_name: str | None) -> bool:
    if map_id and int(map_id) in CAPITAL_CITY_MAP_IDS:
        return True
    if zone_name and zone_name in CAPITAL_CITY_NAMES:
        return True
    return False


def _aggregate_wilderness_zones(conn: sqlite3.Connection, char_guid: str) -> list[dict[str, Any]]:
    """Aggregate wilderness footprints: exclude capital cities and deduplicate indoor subzones by map_id."""
    zs_rows = conn.execute(
        """
        SELECT map_id, zone_name, active_seconds, entered_at, level
        FROM zone_sessions
        WHERE char_guid = ?
        """,
        (char_guid,),
    ).fetchall()
    q_rows = conn.execute(
        "SELECT map_id, zone_name FROM quest_events WHERE char_guid = ?", (char_guid,)
    ).fetchall()
    d_rows = conn.execute(
        "SELECT map_id, zone_name FROM death_records WHERE char_guid = ?", (char_guid,)
    ).fetchall()

    # Determine canonical display name per map_id (prefer highest accumulated seconds)
    name_weights: dict[int, dict[str, int]] = {}
    for r in zs_rows:
        mid = int(r["map_id"] or 0)
        zn = r["zone_name"] or ""
        if mid > 0 and zn and zn != "未知区域":
            name_weights.setdefault(mid, {})[zn] = name_weights.get(mid, {}).get(zn, 0) + int(r["active_seconds"] or 0) + 1
    for r in q_rows:
        mid = int(r["map_id"] or 0)
        zn = r["zone_name"] or ""
        if mid > 0 and zn and zn != "未知区域":
            name_weights.setdefault(mid, {})[zn] = name_weights.get(mid, {}).get(zn, 0) + 1
    canonical_by_map: dict[int, str] = {
        mid: max(cands.items(), key=lambda kv: kv[1])[0] for mid, cands in name_weights.items() if cands
    }
    map_by_canonical_name: dict[str, int] = {}
    for mid, zname in canonical_by_map.items():
        map_by_canonical_name.setdefault(zname, mid)

    buckets: dict[str, dict[str, Any]] = {}

    def ensure(map_id: int | None, raw_zone: str | None) -> dict[str, Any] | None:
        mid = int(map_id or 0)
        if mid == 0 and raw_zone and raw_zone in map_by_canonical_name:
            mid = map_by_canonical_name[raw_zone]
        zname = (canonical_by_map.get(mid) if mid > 0 else None) or (raw_zone or "") or "未知区域"
        if _is_capital_city(mid, zname) or (mid <= 0 and zname == "未知区域"):
            return None
        key = f"map:{mid}" if mid > 0 else f"name:{zname}"
        if key not in buckets:
            buckets[key] = {
                "map_id": mid,
                "zone_name": zname,
                "total_sec": 0,
                "first_visited": "",
                "min_level": 999,
                "max_level": 0,
                "levels_set": set(),
                "quests": 0,
                "deaths": 0,
            }
        return buckets[key]

    for r in zs_rows:
        b = ensure(r["map_id"], r["zone_name"])
        if not b:
            continue
        b["total_sec"] += int(r["active_seconds"] or 0)
        lv = int(r["level"] or 0)
        if lv > 0:
            b["levels_set"].add(lv)
            if lv < b["min_level"]:
                b["min_level"] = lv
            if lv > b["max_level"]:
                b["max_level"] = lv
        ent = r["entered_at"] or ""
        if ent and (not b["first_visited"] or ent < b["first_visited"]):
            b["first_visited"] = ent

    for r in q_rows:
        b = ensure(r["map_id"], r["zone_name"])
        if b:
            b["quests"] += 1

    for r in d_rows:
        b = ensure(r["map_id"], r["zone_name"])
        if b:
            b["deaths"] += 1

    results: list[dict[str, Any]] = []
    for b in buckets.values():
        if b["total_sec"] <= 0 and b["quests"] <= 0 and b["deaths"] <= 0:
            continue
        min_lv = 1 if b["min_level"] == 999 else b["min_level"]
        max_lv = max(min_lv, b["max_level"])
        results.append(
            {
                "zone_name": b["zone_name"],
                "total_sec": b["total_sec"],
                "seconds": b["total_sec"],
                "hours": _sec_to_hours(b["total_sec"]),
                "first_visited": b["first_visited"],
                "level_band": f"Lv.{min_lv}-{max_lv}",
                "levels_visited": len(b["levels_set"]) or 1,
                "quests": b["quests"],
                "deaths": b["deaths"],
            }
        )
    results.sort(key=lambda x: (x["total_sec"], x["quests"]), reverse=True)
    return results


def _copper_to_gold(copper: int) -> float:
    return round(copper / 10000.0, 4)


def _sec_to_hours(sec: int) -> float:
    return round(sec / 3600.0, 2)


def _nemesis_rows(conn: sqlite3.Connection, guid: str, limit: int) -> list[sqlite3.Row]:
    """Keep legacy NPC history separate from confirmed open-world players."""
    return conn.execute(
        """
        SELECT killer_name, COUNT(*) AS deaths_caused,
               GROUP_CONCAT(DISTINCT zone_name) AS zones,
               MIN(level) AS first_level, MAX(level) AS last_level,
               CASE WHEN rival_key != '' THEN
                   (SELECT COUNT(*) FROM pvp_kills p WHERE p.char_guid = :guid
                    AND p.is_bg = 0 AND p.victim_name = d.rival_key COLLATE NOCASE)
               ELSE
                   (SELECT COALESCE(SUM(kill_count), 0) FROM combat_stats c
                    WHERE c.char_guid = :guid AND c.npc_name = d.killer_name)
               END AS revenge_kills
        FROM death_records d
        WHERE char_guid = :guid AND killer_name != '' AND rival_removed = 0
          AND (rival_key != '' OR rival_source = 'other'
               OR (rival_source = '' AND rival_updated_at = 0))
        GROUP BY rival_key, killer_name
        ORDER BY deaths_caused DESC, killer_name
        LIMIT :limit
        """,
        {"guid": guid, "limit": limit},
    ).fetchall()


class ChronicleAnalytics:
    """High-level growth-companion analytics over the local SQLite database."""

    def __init__(self, db_path: Path | str = DEFAULT_DB_PATH) -> None:
        self.db_path = Path(db_path)
        init_db(self.db_path)

    def _conn(self) -> sqlite3.Connection:
        return get_connection(self.db_path)

    def list_characters(self) -> list[dict[str, Any]]:
        with self._conn() as conn:
            rows = conn.execute(
                """
                SELECT char_guid, name, realm, faction, race, class_token, class_name,
                       game_flavor, current_level, total_played_sec, last_money_copper, updated_at,
                       source_kind, schema_version, addon_version, source_sha256, observed_at, imported_at
                FROM characters LEFT JOIN character_sources USING (char_guid)
                ORDER BY COALESCE(source_kind = 'demo', 0), observed_at DESC, updated_at DESC, char_guid
                """
            ).fetchall()
        return [
            {
                **dict(r),
                "total_played_hours": _sec_to_hours(r["total_played_sec"]),
                "gold_balance": _copper_to_gold(r["last_money_copper"]),
            }
            for r in rows
        ]

    def resolve_char_guid(self, character: str | None = None) -> str | None:
        chars = self.list_characters()
        if not chars:
            return None
        if not character:
            return chars[0]["char_guid"]
        q = character.strip().casefold()
        if not q:
            return None
        # Exact GUID is authoritative. Never silently select a different
        # character merely because their name/realm is first in the list.
        for c in chars:
            if c["char_guid"] == character:
                return c["char_guid"]
        for field in ("char_guid", "name"):
            matches = [c["char_guid"] for c in chars if c[field].casefold() == q]
            if matches:
                return matches[0] if len(matches) == 1 else None
        matches = [
            c["char_guid"] for c in chars
            if q in c["name"].casefold() or q in c["realm"].casefold()
        ]
        return matches[0] if len(matches) == 1 else None

    def get_character_overview(self, char_guid: str) -> dict[str, Any]:
        with self._conn() as conn:
            ch = conn.execute("SELECT * FROM characters WHERE char_guid = ?", (char_guid,)).fetchone()
            if not ch:
                return {"error": f"Character not found: {char_guid}"}

            totals, kpi_sources = career_stats.overview(conn, char_guid)
            quest_count = totals["quest_count"]
            total_kills = totals["total_kills"]
            total_deaths = totals["total_deaths"]
            wilderness_zones = _aggregate_wilderness_zones(conn, char_guid)
            unique_zones = len(wilderness_zones)

            level_rows = conn.execute(
                """
                SELECT level, reached_at, level_played_sec, total_played_sec, zone_name, trigger_source
                FROM level_history
                WHERE char_guid = ?
                ORDER BY level ASC
                """,
                (char_guid,),
            ).fetchall()

            top_zones = wilderness_zones[:8]

            top_nemesis = _nemesis_rows(conn, char_guid, 1)
            nemesis_info = None
            if top_nemesis:
                nemesis_info = {
                    k: top_nemesis[0][k] for k in ("killer_name", "deaths_caused", "revenge_kills")
                }

            top_companion = conn.execute(
                """
                SELECT companion_name, class_name, together_seconds
                FROM party_companions
                WHERE char_guid = ?
                ORDER BY together_seconds DESC
                LIMIT 1
                """,
                (char_guid,),
            ).fetchone()

            recent_milestones = conn.execute(
                """
                SELECT level, occurred_at, milestone_type, title, zone_name, screenshot_path
                FROM milestones
                WHERE char_guid = ?
                ORDER BY occurred_at DESC
                LIMIT 8
                """,
                (char_guid,),
            ).fetchall()

            gold_cats = conn.execute(
                """
                SELECT category,
                       SUM(CASE WHEN delta_copper > 0 THEN delta_copper ELSE 0 END) AS inc,
                       SUM(CASE WHEN delta_copper < 0 THEN ABS(delta_copper) ELSE 0 END) AS exp
                FROM gold_ledger
                WHERE char_guid = ? AND source_id > -20000000
                GROUP BY category
                """,
                (char_guid,),
            ).fetchall()

            flight_agg = conn.execute(
                """
                SELECT COUNT(*) AS cnt,
                       COALESCE(SUM(duration_sec), 0) AS sec,
                       COALESCE(SUM(cost_copper), 0) AS cost
                FROM flight_records
                WHERE char_guid = ?
                """,
                (char_guid,),
            ).fetchone()

            top_route_row = conn.execute(
                """
                SELECT from_zone, to_zone, COUNT(*) AS trips
                FROM flight_records
                WHERE char_guid = ?
                GROUP BY from_zone, to_zone
                ORDER BY trips DESC
                LIMIT 1
                """,
                (char_guid,),
            ).fetchone()

            legacy_agg = conn.execute(
                """
                SELECT COUNT(*) AS total,
                       COALESCE(SUM(completed), 0) AS done,
                       COALESCE(SUM(CASE WHEN is_explore = 1 AND completed = 1 THEN 1 ELSE 0 END), 0) AS explore_done
                FROM legacy_challenges
                WHERE char_guid = ?
                """,
                (char_guid,),
            ).fetchone()

        cat_map = {r["category"]: (r["inc"], r["exp"]) for r in gold_cats}
        traits: list[dict[str, str]] = []
        if quest_count >= 20 and quest_count * 8 >= total_kills:
            traits.append({"tag": "细品剧情派", "desc": f"累计完成 {quest_count} 个艾泽拉斯任务"})
        elif total_kills >= 100:
            traits.append({"tag": "野外猎手", "desc": f"累计击败 {total_kills} 名敌手"})
        else:
            desc = f"已留下 {unique_zones} 张地图足迹" if unique_zones else "还没有野外足迹记录"
            traits.append({"tag": "启程冒险者", "desc": desc})

        if nemesis_info and nemesis_info["revenge_kills"] > 0:
            traits.append({"tag": "恩怨必报", "desc": f"记录到 {nemesis_info['revenge_kills']} 次击败与宿敌 {nemesis_info['killer_name']} 同名的目标"})
        elif total_deaths > 0:
            traits.append({"tag": "越挫越勇", "desc": f"历经 {total_deaths} 次阵亡仍在前行"})

        ah_inc = cat_map.get("ah", (0, 0))[0]
        quest_inc = cat_map.get("quest", (0, 0))[0]
        repair_exp = cat_map.get("repair", (0, 0))[1]
        if ah_inc > quest_inc and ah_inc >= 100000:
            traits.append({"tag": "地精商贩", "desc": f"拍卖行累计创收 {_copper_to_gold(ah_inc)}g"})
        elif repair_exp >= 50000:
            traits.append({"tag": "铁匠铺 VIP", "desc": f"修理装备累计花费 {_copper_to_gold(repair_exp)}g"})
        elif unique_zones >= 5:
            traits.append({"tag": "艾泽拉斯行者", "desc": f"足迹已遍布 {unique_zones} 张地图"})

        archetype_title = " · ".join(t["tag"] for t in traits[:2]) if traits else "艾泽拉斯行者"

        return {
            "character": {
                **dict(ch),
                "total_played_hours": _sec_to_hours(ch["total_played_sec"]),
                "gold_balance": _copper_to_gold(ch["last_money_copper"]),
            },
            "adventurer_profile": {
                "title": archetype_title,
                "traits": traits,
            },
            "kpi_sources": kpi_sources,
            "kpis": {
                "total_played_hours": _sec_to_hours(ch["total_played_sec"]),
                "quest_count": quest_count,
                "unique_zones": unique_zones,
                "gold_balance": _copper_to_gold(ch["last_money_copper"]),
                "total_kills": total_kills,
                "total_deaths": total_deaths,
            },
            "level_curve": [
                {
                    "level": r["level"],
                    "reached_at": r["reached_at"],
                    "hours": _sec_to_hours(r["level_played_sec"]),
                    "seconds": r["level_played_sec"],
                    "zone": r["zone_name"],
                    "trigger": r["trigger_source"],
                }
                for r in level_rows
            ],
            "top_zones": [
                {
                    "zone_name": r["zone_name"],
                    "hours": _sec_to_hours(r["total_sec"]),
                    "seconds": r["total_sec"],
                    "levels_visited": r["levels_visited"],
                }
                for r in top_zones
            ],
            "top_nemesis": nemesis_info,
            "top_companion": (
                {
                    "name": top_companion["companion_name"],
                    "class_name": top_companion["class_name"],
                    "hours": _sec_to_hours(top_companion["together_seconds"]),
                }
                if top_companion
                else None
            ),
            "flight_summary": {
                "total_flights": flight_agg["cnt"],
                "total_flight_minutes": round(flight_agg["sec"] / 60.0, 1),
                "total_flight_hours": _sec_to_hours(flight_agg["sec"]),
                "total_cost_gold": _copper_to_gold(flight_agg["cost"]),
                "top_route": (
                    f"{top_route_row['from_zone']} → {top_route_row['to_zone']} ({top_route_row['trips']} 次)"
                    if top_route_row
                    else None
                ),
            },
            "legacy_summary": {
                "total": legacy_agg["total"],
                "completed": legacy_agg["done"],
                "explore_completed": legacy_agg["explore_done"],
            },
            "recent_milestones": [dict(r) for r in recent_milestones],
        }

    def get_level_journey(
        self, char_guid: str, from_level: int = 1, to_level: int = 60
    ) -> dict[str, Any]:
        with self._conn() as conn:
            levels = conn.execute(
                """
                SELECT level, reached_at, level_played_sec, total_played_sec, zone_name, trigger_source
                FROM level_history
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                ORDER BY level ASC
                """,
                (char_guid, from_level, to_level),
            ).fetchall()

            zones = conn.execute(
                """
                SELECT zone_name, SUM(active_seconds) AS sec
                FROM zone_sessions
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                GROUP BY zone_name
                ORDER BY sec DESC
                LIMIT 6
                """,
                (char_guid, from_level, to_level),
            ).fetchall()

            quests = conn.execute(
                """
                SELECT COUNT(*) AS cnt, COALESCE(SUM(xp_reward), 0) AS xp,
                       COALESCE(SUM(copper_reward), 0) AS copper
                FROM quest_events
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                """,
                (char_guid, from_level, to_level),
            ).fetchone()

            kills = conn.execute(
                """
                SELECT npc_name, npc_rank, SUM(kill_count) AS cnt
                FROM combat_stats
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                GROUP BY npc_name, npc_rank
                ORDER BY cnt DESC
                LIMIT 6
                """,
                (char_guid, from_level, to_level),
            ).fetchall()

            deaths = conn.execute(
                """
                SELECT level, zone_name, killer_name, killing_spell, died_at
                FROM death_records
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                ORDER BY died_at ASC
                """,
                (char_guid, from_level, to_level),
            ).fetchall()

            gold_in = conn.execute(
                """
                SELECT COALESCE(SUM(delta_copper), 0)
                FROM gold_ledger
                WHERE char_guid = ? AND level BETWEEN ? AND ? AND delta_copper > 0 AND source_id > -20000000
                """,
                (char_guid, from_level, to_level),
            ).fetchone()[0]

            gold_out = conn.execute(
                """
                SELECT COALESCE(SUM(ABS(delta_copper)), 0)
                FROM gold_ledger
                WHERE char_guid = ? AND level BETWEEN ? AND ? AND delta_copper < 0 AND source_id > -20000000
                """,
                (char_guid, from_level, to_level),
            ).fetchone()[0]

            milestones = conn.execute(
                """
                SELECT level, occurred_at, milestone_type, title, zone_name
                FROM milestones
                WHERE char_guid = ? AND level BETWEEN ? AND ?
                ORDER BY occurred_at ASC
                """,
                (char_guid, from_level, to_level),
            ).fetchall()

        total_sec = sum(r["level_played_sec"] for r in levels)
        total_zone_sec = sum(r["sec"] for r in zones) or 1
        span_days = 0
        if len(levels) >= 2 and levels[0]["reached_at"] and levels[-1]["reached_at"]:
            t0 = datetime.fromisoformat(levels[0]["reached_at"])
            t1 = datetime.fromisoformat(levels[-1]["reached_at"])
            span_days = max(1, (t1 - t0).days + 1)
        elif len(levels) == 1 and levels[0]["reached_at"]:
            span_days = 1

        return {
            "range": {"from_level": from_level, "to_level": to_level},
            "summary": {
                "levels_recorded": len(levels),
                "total_hours": _sec_to_hours(total_sec),
                "calendar_span_days": span_days,
                "quests_completed": quests["cnt"],
                "quest_gold_earned": _copper_to_gold(quests["copper"]),
                "total_gold_earned": _copper_to_gold(gold_in),
                "total_gold_spent": _copper_to_gold(gold_out),
                "death_count": len(deaths),
            },
            "top_zones": [
                {
                    "zone_name": r["zone_name"],
                    "hours": _sec_to_hours(r["sec"]),
                    "share_pct": round(r["sec"] * 100.0 / total_zone_sec, 1),
                }
                for r in zones
            ],
            "top_kills": [dict(r) for r in kills],
            "deaths": [dict(r) for r in deaths],
            "milestones": [dict(r) for r in milestones],
            "levels": [
                {
                    "level": r["level"],
                    "reached_at": r["reached_at"],
                    "hours": _sec_to_hours(r["level_played_sec"]),
                    "zone": r["zone_name"],
                    "trigger": r["trigger_source"],
                }
                for r in levels
            ],
        }

    def get_zone_footprint(self, char_guid: str, zone_name: str | None = None) -> dict[str, Any]:
        with self._conn() as conn:
            if zone_name:
                sessions = conn.execute(
                    """
                    SELECT level, subzone_name, entered_at, active_seconds
                    FROM zone_sessions
                    WHERE char_guid = ? AND zone_name LIKE ?
                    ORDER BY entered_at ASC
                    """,
                    (char_guid, f"%{zone_name}%"),
                ).fetchall()
                quests = conn.execute(
                    """
                    SELECT quest_title, level, turned_in_at, copper_reward
                    FROM quest_events
                    WHERE char_guid = ? AND zone_name LIKE ?
                    ORDER BY turned_in_at ASC
                    LIMIT 30
                    """,
                    (char_guid, f"%{zone_name}%"),
                ).fetchall()
                deaths = conn.execute(
                    """
                    SELECT level, killer_name, killing_spell, died_at
                    FROM death_records
                    WHERE char_guid = ? AND zone_name LIKE ?
                    ORDER BY died_at ASC
                    """,
                    (char_guid, f"%{zone_name}%"),
                ).fetchall()
                total_sec = sum(r["active_seconds"] for r in sessions)
                return {
                    "zone_query": zone_name,
                    "total_hours": _sec_to_hours(total_sec),
                    "visit_count": len(sessions),
                    "levels_visited": sorted({r["level"] for r in sessions}),
                    "quest_count": len(quests),
                    "death_count": len(deaths),
                    "sample_quests": [dict(r) for r in quests[:12]],
                    "deaths": [dict(r) for r in deaths],
                }

            rows = _aggregate_wilderness_zones(conn, char_guid)

        return {
            "zones": [
                {
                    "zone_name": r["zone_name"],
                    "hours": r["hours"],
                    "seconds": r["seconds"],
                    "first_visited": r["first_visited"],
                    "level_band": r["level_band"],
                    "quests": r["quests"],
                    "deaths": r["deaths"],
                }
                for r in rows
            ]
        }

    def get_nemesis_and_kills(self, char_guid: str, top_n: int = 10) -> dict[str, Any]:
        with self._conn() as conn:
            nemesis_list = []
            for r in _nemesis_rows(conn, char_guid, top_n):
                revenge = r["revenge_kills"]
                nemesis_list.append(
                    {
                        "killer_name": r["killer_name"],
                        "deaths_caused": r["deaths_caused"],
                        "revenge_kills": revenge,
                        "avenged": revenge > 0,
                        "zones": r["zones"],
                        "level_range": f"Lv.{r['first_level']}-{r['last_level']}",
                    }
                )

            top_hunted = conn.execute(
                """
                SELECT npc_name, npc_rank, SUM(kill_count) AS total_kills
                FROM combat_stats
                WHERE char_guid = ?
                GROUP BY npc_name, npc_rank
                ORDER BY total_kills DESC
                LIMIT ?
                """,
                (char_guid, top_n),
            ).fetchall()

            companions = conn.execute(
                """
                SELECT companion_name, class_name, together_seconds, last_seen_at
                FROM party_companions
                WHERE char_guid = ?
                ORDER BY together_seconds DESC
                LIMIT ?
                """,
                (char_guid, top_n),
            ).fetchall()

        return {
            "nemesis": nemesis_list,
            "top_hunted": [dict(r) for r in top_hunted],
            "companions": [
                {
                    "name": r["companion_name"],
                    "class_name": r["class_name"],
                    "hours": _sec_to_hours(r["together_seconds"]),
                    "last_seen_at": r["last_seen_at"],
                }
                for r in companions
            ],
        }

    def get_gold_analytics(self, char_guid: str) -> dict[str, Any]:
        with self._conn() as conn:
            peak = conn.execute(
                """SELECT copper, level, observed_at FROM gold_balance_peaks
                   WHERE char_guid = ?
                   ORDER BY copper DESC, observed_at = 0, observed_at, level = 0, level LIMIT 1""",
                (char_guid,),
            ).fetchone()
            status = conn.execute(
                "SELECT gold_unverified FROM characters WHERE char_guid = ?", (char_guid,)
            ).fetchone()
            by_cat = conn.execute(
                """
                SELECT category,
                       SUM(CASE WHEN delta_copper > 0 THEN delta_copper ELSE 0 END) AS income_c,
                       SUM(CASE WHEN delta_copper < 0 THEN ABS(delta_copper) ELSE 0 END) AS expense_c,
                       CASE WHEN MIN(source_id) < 0 AND MAX(entry_count) IS NULL THEN NULL
                            ELSE SUM(source_id > 0) + COALESCE(MAX(entry_count), 0) END AS tx_count
                FROM gold_ledger LEFT JOIN gold_rollup_counts USING (char_guid, category)
                WHERE char_guid = ? AND source_id > -20000000
                GROUP BY category
                ORDER BY (income_c + expense_c) DESC
                """,
                (char_guid,),
            ).fetchall()

            by_level = conn.execute(
                """
                SELECT p.level, p.copper AS peak_balance_c,
                       SUM(CASE WHEN delta_copper > 0 THEN delta_copper ELSE 0 END) AS income_c,
                       SUM(CASE WHEN delta_copper < 0 THEN ABS(delta_copper) ELSE 0 END) AS expense_c
                FROM gold_balance_peaks p LEFT JOIN gold_ledger g
                  ON g.char_guid = p.char_guid AND g.level = p.level AND g.source_id > 0
                WHERE p.char_guid = ? AND p.level > 0
                GROUP BY p.level
                ORDER BY p.level ASC
                """,
                (char_guid,),
            ).fetchall()

            biggest_expense = conn.execute(
                """
                SELECT level, zone_name, category, delta_copper, recorded_at
                FROM gold_ledger
                WHERE char_guid = ? AND delta_copper < 0 AND (source_id > 0 OR source_id <= -20000000)
                ORDER BY delta_copper ASC
                LIMIT 5
                """,
                (char_guid,),
            ).fetchall()

            richest_day = conn.execute(
                """
                SELECT substr(recorded_at, 1, 10) AS day, SUM(delta_copper) AS net_c
                FROM gold_ledger
                WHERE char_guid = ? AND source_id > 0 AND recorded_at <> ''
                GROUP BY day
                HAVING net_c > 0
                ORDER BY net_c DESC
                LIMIT 1
                """,
                (char_guid,),
            ).fetchone()

        return {
            "peak_balance": {
                "balance_gold": _copper_to_gold(peak["copper"]),
                "balance_copper": peak["copper"],
                "level": peak["level"] or None,
                "recorded_at": ts_to_iso(peak["observed_at"]) or None,
            } if peak else None,
            "unverified": bool(status and status[0]),
            "by_category": [
                {
                    "category": r["category"],
                    "income_gold": _copper_to_gold(r["income_c"]),
                    "expense_gold": _copper_to_gold(r["expense_c"]),
                    "tx_count": r["tx_count"],
                }
                for r in by_cat
            ],
            "net_worth_by_level": [
                {
                    "level": r["level"],
                    "balance_gold": _copper_to_gold(r["peak_balance_c"]),
                    "income_gold": _copper_to_gold(r["income_c"]),
                    "expense_gold": _copper_to_gold(r["expense_c"]),
                }
                for r in by_level
            ],
            "biggest_expenses": [
                {
                    "level": r["level"],
                    "zone": r["zone_name"],
                    "category": r["category"],
                    "spent_gold": _copper_to_gold(abs(r["delta_copper"])),
                    "recorded_at": r["recorded_at"],
                }
                for r in biggest_expense
            ],
            "richest_day": (
                {"day": richest_day["day"], "net_gold": _copper_to_gold(richest_day["net_c"])}
                if richest_day
                else None
            ),
        }

    def get_milestones(
        self,
        char_guid: str,
        milestone_type: str | None = None,
        from_level: int | None = None,
        to_level: int | None = None,
    ) -> list[dict[str, Any]]:
        clauses = ["char_guid = ?"]
        params: list[Any] = [char_guid]
        if milestone_type:
            clauses.append("milestone_type = ?")
            params.append(milestone_type)
        if from_level is not None:
            clauses.append("level >= ?")
            params.append(from_level)
        if to_level is not None:
            clauses.append("level <= ?")
            params.append(to_level)

        sql = f"""
            SELECT level, occurred_at, milestone_type, title, zone_name, subzone_name,
                   detail_json, screenshot_path
            FROM milestones
            WHERE {' AND '.join(clauses)}
            ORDER BY occurred_at DESC
        """
        with self._conn() as conn:
            rows = conn.execute(sql, params).fetchall()
        out = []
        for r in rows:
            item = dict(r)
            try:
                item["detail"] = json.loads(item.pop("detail_json") or "{}")
            except json.JSONDecodeError:
                item["detail"] = {}
            out.append(item)
        return out

    def get_flight_analytics(self, char_guid: str, top_n: int = 10) -> dict[str, Any]:
        with self._conn() as conn:
            agg = conn.execute(
                """
                SELECT COUNT(*) AS cnt,
                       COALESCE(SUM(duration_sec), 0) AS total_sec,
                       COALESCE(SUM(cost_copper), 0) AS total_cost
                FROM flight_records
                WHERE char_guid = ?
                """,
                (char_guid,),
            ).fetchone()

            routes = conn.execute(
                """
                SELECT from_zone, to_zone, COUNT(*) AS trips,
                       SUM(duration_sec) AS total_sec,
                       SUM(cost_copper) AS total_cost
                FROM flight_records
                WHERE char_guid = ?
                GROUP BY from_zone, to_zone
                ORDER BY trips DESC, total_sec DESC
                LIMIT ?
                """,
                (char_guid, top_n),
            ).fetchall()

            longest = conn.execute(
                """
                SELECT from_zone, to_zone, duration_sec, level, started_at
                FROM flight_records
                WHERE char_guid = ?
                ORDER BY duration_sec DESC
                LIMIT 1
                """,
                (char_guid,),
            ).fetchone()

            recent = conn.execute(
                """
                SELECT level, from_zone, from_subzone, to_zone, to_subzone,
                       duration_sec, cost_copper, started_at
                FROM flight_records
                WHERE char_guid = ?
                ORDER BY started_at DESC
                LIMIT 15
                """,
                (char_guid,),
            ).fetchall()

        return {
            "summary": {
                "total_flights": agg["cnt"],
                "total_flight_minutes": round(agg["total_sec"] / 60.0, 1),
                "total_flight_hours": _sec_to_hours(agg["total_sec"]),
                "total_cost_gold": _copper_to_gold(agg["total_cost"]),
                "longest_flight": (
                    {
                        "route": f"{longest['from_zone']} → {longest['to_zone']}",
                        "duration_sec": longest["duration_sec"],
                        "level": longest["level"],
                        "started_at": longest["started_at"],
                    }
                    if longest
                    else None
                ),
            },
            "top_routes": [
                {
                    "route": f"{r['from_zone']} → {r['to_zone']}",
                    "from_zone": r["from_zone"],
                    "to_zone": r["to_zone"],
                    "trips": r["trips"],
                    "total_minutes": round(r["total_sec"] / 60.0, 1),
                    "total_cost_gold": _copper_to_gold(r["total_cost"]),
                }
                for r in routes
            ],
            "recent_flights": [
                {
                    "level": r["level"],
                    "route": f"{r['from_zone']} → {r['to_zone']}",
                    "duration_sec": r["duration_sec"],
                    "cost_gold": _copper_to_gold(r["cost_copper"]),
                    "started_at": r["started_at"],
                }
                for r in recent
            ],
        }

    def get_legacy_progress(
        self,
        char_guid: str | None = None,
        category: str | None = None,
        only_near_complete: bool = False,
    ) -> dict[str, Any]:
        """Account-wide Legacy Family Tree + per-character near-complete sprint list."""
        with self._conn() as conn:
            # Exploration status belongs to this character. Don't borrow a more
            # complete snapshot from another account, an alt, or the demo.
            selected = char_guid or self.resolve_char_guid()
            snap_guid = selected if conn.execute(
                "SELECT 1 FROM legacy_challenges WHERE char_guid = ? LIMIT 1", (selected,)
            ).fetchone() else None
            # Only an identical file fingerprint confirms a common source.
            # Unattributed older imports remain isolated until the next sync.
            family = {
                r[0] for r in conn.execute(
                    """SELECT char_guid FROM characters LEFT JOIN character_sources USING (char_guid)
                       WHERE char_guid = ? OR (source_sha256 <> '' AND source_sha256 =
                           (SELECT source_sha256 FROM character_sources WHERE char_guid = ?))""",
                    (selected, selected),
                )
            }

            challenges: list[dict[str, Any]] = []
            if snap_guid:
                clauses = ["char_guid = ?"]
                params: list[Any] = [snap_guid]
                if category:
                    clauses.append("cat_name LIKE ?")
                    params.append(f"%{category}%")
                if only_near_complete:
                    clauses.append("completed = 0 AND pct >= 50")
                rows = conn.execute(
                    f"""
                    SELECT achievement_id, cat_name, name, completed, cur_val, max_val,
                           pct, is_explore, zone_key, missing_json, earned_date
                    FROM legacy_challenges
                    WHERE {' AND '.join(clauses)}
                    ORDER BY completed ASC, pct DESC, achievement_id ASC
                    """,
                    params,
                ).fetchall()
                for r in rows:
                    item = dict(r)
                    item["completed"] = bool(item["completed"])
                    item["is_explore"] = bool(item["is_explore"])
                    try:
                        item["missing"] = json.loads(item.pop("missing_json") or "[]")
                    except json.JSONDecodeError:
                        item["missing"] = []
                    challenges.append(item)

            # 2. Cross-character Family Contributions (combining legacy_unlocks + achievement milestones)
            unlock_rows = conn.execute(
                """
                SELECT lu.char_guid, c.name AS char_name, c.class_name, c.current_level,
                       lu.achievement_id, lu.name, lu.cat_name, lu.is_explore,
                       lu.level, lu.zone_name, lu.subzone_name, lu.unlocked_at
                FROM legacy_unlocks lu
                JOIN characters c ON c.char_guid = lu.char_guid
                ORDER BY lu.unlocked_at DESC
                """
            ).fetchall()

            seen_keys: set[tuple[str, str]] = set()
            unlock_history: list[dict[str, Any]] = []
            family_map: dict[str, dict[str, Any]] = {}

            def add_unlock(
                cg: str,
                cname: str,
                cls: str,
                cur_lv: int,
                title: str,
                cat_n: str,
                is_exp: bool,
                lv: int,
                zone: str,
                sub: str,
                when: str,
            ) -> None:
                clean_title = title.replace("达成成就：", "").replace("传承探索制霸：", "").replace("达成传承挑战：", "")
                k = (cg, clean_title)
                if k in seen_keys:
                    return
                seen_keys.add(k)
                unlock_history.append(
                    {
                        "char_guid": cg,
                        "char_name": cname,
                        "class_name": cls,
                        "name": clean_title,
                        "cat_name": cat_n,
                        "is_explore": is_exp,
                        "level": lv,
                        "zone_name": zone,
                        "subzone_name": sub,
                        "unlocked_at": when,
                    }
                )
                fam = family_map.setdefault(
                    cg,
                    {
                        "char_guid": cg,
                        "char_name": cname,
                        "class_name": cls,
                        "current_level": cur_lv,
                        "unlocked_count": 0,
                        "items": [],
                    },
                )
                fam["unlocked_count"] += 1
                fam["items"].append(clean_title)

            for r in unlock_rows:
                if r["char_guid"] not in family:
                    continue
                add_unlock(
                    r["char_guid"], r["char_name"], r["class_name"], r["current_level"],
                    r["name"], r["cat_name"], bool(r["is_explore"]),
                    r["level"], r["zone_name"], r["subzone_name"], r["unlocked_at"],
                )

            # Backfill legacy achievements recorded earlier as milestones (e.g. 探索赤脊山!)
            ms_rows = conn.execute(
                """
                SELECT m.char_guid, c.name AS char_name, c.class_name, c.current_level,
                       m.milestone_type, m.title, m.level, m.zone_name, m.subzone_name, m.occurred_at
                FROM milestones m
                JOIN characters c ON c.char_guid = m.char_guid
                WHERE m.milestone_type IN ('achievement', 'heritage_explore', 'heritage_challenge')
                ORDER BY m.occurred_at DESC
                """
            ).fetchall()
            for r in ms_rows:
                if r["char_guid"] not in family:
                    continue
                is_exp = r["milestone_type"] == "heritage_explore" or ("探索" in r["title"])
                add_unlock(
                    r["char_guid"], r["char_name"], r["class_name"], r["current_level"],
                    r["title"], "探索" if is_exp else "传承挑战", is_exp,
                    r["level"], r["zone_name"], r["subzone_name"], r["occurred_at"],
                )

        total_c = len(challenges)
        done_c = sum(1 for c in challenges if c["completed"])
        exp_total = sum(1 for c in challenges if c["is_explore"])
        exp_done = sum(1 for c in challenges if c["is_explore"] and c["completed"])
        near_complete = [c for c in challenges if not c["completed"]][:12]
        family_list = sorted(family_map.values(), key=lambda x: x["unlocked_count"], reverse=True)

        return {
            "snapshot_guid": snap_guid,
            "summary": {
                "total_challenges": total_c,
                "completed_challenges": done_c,
                "explore_total": exp_total,
                "explore_completed": exp_done,
                "family_characters": len(family),
                "recorded_unlocks": len(unlock_history),
            },
            "family_contributions": family_list,
            "near_complete": near_complete,
            "unlock_history": unlock_history[:30],
        }

    def query_readonly_sql(self, sql: str, limit: int = 100) -> dict[str, Any]:
        """Execute a strictly read-only SELECT/WITH SQL query against SQLite."""
        cleaned = sql.strip().rstrip(";")
        if not cleaned:
            raise ValueError("SQL query must not be empty.")
        if ";" in cleaned:
            raise ValueError("Only a single SELECT statement is allowed.")
        upper = cleaned.upper()
        if not (upper.startswith("SELECT ") or upper.startswith("WITH ")):
            raise ValueError("Only SELECT / WITH read-only queries are permitted.")
        if _FORBIDDEN_SQL_RE.search(cleaned):
            raise ValueError("Query contains forbidden non-read-only SQL keywords.")

        uri = f"file:{self.db_path}?mode=ro"
        conn = sqlite3.connect(uri, uri=True)
        conn.row_factory = sqlite3.Row
        try:
            rows = conn.execute(cleaned).fetchmany(limit)
            return {
                "row_count": len(rows),
                "truncated": len(rows) == limit,
                "rows": [dict(r) for r in rows],
            }
        finally:
            conn.close()

    def build_travel_journal_markdown(self, char_guid: str) -> dict[str, Any]:
        """Generate a shareable ForeverTale Markdown travel journal report for a character."""
        ov = self.get_character_overview(char_guid)
        zones = self.get_zone_footprint(char_guid)
        nem = self.get_nemesis_and_kills(char_guid, top_n=5)
        gold = self.get_gold_analytics(char_guid)
        flights = self.get_flight_analytics(char_guid, top_n=5)
        legacy = self.get_legacy_progress(char_guid=char_guid)
        milestones = self.get_milestones(char_guid)

        c = ov["character"]
        k = ov["kpis"]
        prof = ov.get("adventurer_profile") or {"title": "艾泽拉斯旅人", "traits": []}
        fl_sum = flights.get("summary") or {}
        leg_sum = legacy.get("summary") or {}
        sources = " · ".join(
            f"{label}取自{career_stats.SOURCE_LABELS[ov['kpi_sources'][key]['source']]}"
            for key, (_, _, label) in career_stats.METRICS.items()
        )

        lines = [
            f"# ForeverTale · 艾泽拉斯旅行手账 — {c['name']}（{c['realm']}）",
            "",
            f"> **Lv.{c['current_level']} {c.get('race') or ''} {c.get('class_name') or ''}** · 冒险画像：**{prof.get('title', '艾泽拉斯旅人')}**",
            "",
            "## 一、旅途数据总览",
            f"- **累计游玩时长**：{k['total_played_hours']} 小时",
            f"- **足迹与航旅**：踏足 **{k['unique_zones']}** 张地图，乘坐狮鹫/飞龙 **{fl_sum.get('total_flights', 0)}** 次（空中 {fl_sum.get('total_flight_minutes', 0)} 分钟）",
            f"- **任务与征战**：完成 **{k['quest_count']}** 个任务，击败 **{k['total_kills']}** 名敌手，阵亡 **{k['total_deaths']}** 次",
            f"- **统计来源**　{sources}",
            f"- **当前金币资产**：**{k['gold_balance']}g**",
            f"- **传承印记进度**：已点亮 **{leg_sum.get('completed_challenges', 0)}** 项"
            + (f" / {leg_sum['total_challenges']}" if leg_sum.get("total_challenges") else ""),
        ]

        traits = prof.get("traits") or []
        if traits:
            lines.append("")
            lines.append("### 专属冒险标签")
            for t in traits:
                lines.append(f"- **{t.get('tag', '')}**：{t.get('desc', '')}")

        top_zones = zones.get("zones") or []
        if top_zones:
            lines.append("")
            lines.append("## 二、最深足迹 TOP 6")
            lines.append("| 排名 | 地图区域 | 停留时长 | 活跃等级段 | 完成任务 | 阵亡次数 |")
            lines.append("| :---: | :--- | :---: | :---: | :---: | :---: |")
            for idx, z in enumerate(top_zones[:6], start=1):
                lines.append(
                    f"| {idx} | **{z['zone_name']}** | {z['hours']} h | {z['level_band']} | {z['quests']} | {z['deaths']} |"
                )

        top_routes = flights.get("top_routes") or []
        if top_routes:
            lines.append("")
            lines.append("## 三、常飞航线")
            for r in top_routes[:5]:
                lines.append(f"- **{r['route']}**：{r['trips']} 次 · 累计 {r['total_minutes']} 分钟（车费 {r['total_cost_gold']}g）")

        nem_list = nem.get("nemesis") or []
        comp_list = nem.get("companions") or []
        if nem_list or comp_list:
            lines.append("")
            lines.append("## 四、宿敌与同行战友")
            if nem_list:
                n0 = nem_list[0]
                status = f"已反杀 {n0['revenge_kills']} 次成功复仇" if n0.get("avenged") else "尚未复仇，来日方长"
                lines.append(f"- **头号宿敌**：{n0['killer_name']}（让你阵亡 {n0['deaths_caused']} 次，{status}）")
            if comp_list:
                for cp in comp_list[:3]:
                    lines.append(f"- **同行战友**：{cp['name']}（{cp.get('class_name') or '旅伴'} · 并肩 {cp['hours']} 小时）")

        by_cat = gold.get("by_category") or []
        if by_cat:
            lines.append("")
            lines.append("## 五、财富账本摘要")
            if gold.get("richest_day"):
                rd = gold["richest_day"]
                lines.append(f"- **保留明细中净收入最高的一天（UTC）**：{rd['day']}（净入 +{rd['net_gold']}g）")
            for row in by_cat[:5]:
                count = f"{row['tx_count']} 条记录" if row["tx_count"] is not None else "历史条数未知"
                lines.append(f"- {row['category']} 收入 +{row['income_gold']}g / 支出 -{row['expense_gold']}g（{count}）")

        notes = [m for m in milestones if m.get("milestone_type") == "custom_note"]
        highlights = [m for m in milestones if m.get("milestone_type") != "custom_note"]
        if notes:
            lines.append("")
            lines.append("## 六、旅途随笔摘录")
            for m in notes[:12]:
                day = (m.get("occurred_at") or "")[:10]
                lines.append(f"- `{day}` [Lv.{m.get('level', 1)} · {m.get('zone_name') or '艾泽拉斯'}] {m.get('title', '')}")

        if highlights:
            lines.append("")
            lines.append("## 七、高光里程碑")
            for m in highlights[:12]:
                day = (m.get("occurred_at") or "")[:10]
                lines.append(f"- `{day}` [Lv.{m.get('level', 1)} · {m.get('zone_name') or '艾泽拉斯'}] {m.get('title', '')}")

        lines.append("")
        lines.append("---")
        lines.append("*由「ForeverTale」本地静默记录并导出*")

        markdown = "\n".join(lines)
        return {
            "character": c,
            "filename": f"ForeverTale-{c['name']}-Lv{c['current_level']}.md",
            "markdown": markdown,
        }

    def get_pvp_analytics(self, char_guid: str) -> dict[str, Any]:
        """Return 3-pillar PvP analytics (World PvP + class breakdown, Battlegrounds, 1v1 Duels)."""
        with self._conn() as conn:
            sp_row = conn.execute(
                "SELECT lifetime_hk, pvp_rank_number, pvp_rank_name, profile_json FROM server_profile WHERE char_guid = ?",
                (char_guid,),
            ).fetchone()
            lifetime_hk = int(sp_row["lifetime_hk"] or 0) if sp_row else 0
            rank_number = int(sp_row["pvp_rank_number"] or 0) if sp_row else 0
            rank_name = str(sp_row["pvp_rank_name"] or "") if sp_row else ""

            kill_rows = conn.execute(
                """
                SELECT occurred_at, level, is_bg, bg_key, zone_name, victim_name,
                       class_token, class_name, victim_level, victim_guild, honor, source
                FROM pvp_kills
                WHERE char_guid = ?
                ORDER BY occurred_at DESC
                """,
                (char_guid,),
            ).fetchall()

            world_kills = [dict(r) for r in kill_rows if not r["is_bg"]]
            bg_kills = [dict(r) for r in kill_rows if r["is_bg"]]

            class_counts: dict[str, dict[str, Any]] = {}
            zone_counts: dict[str, int] = {}
            for k in world_kills:
                tok = (k.get("class_token") or "UNKNOWN").upper()
                cname = k.get("class_name") or (tok if tok != "UNKNOWN" else "未知职业")
                entry = class_counts.setdefault(tok, {"class_token": tok, "class_name": cname, "kills": 0, "honor": 0})
                entry["kills"] += 1
                entry["honor"] += int(k.get("honor") or 0)
                if k.get("class_name"):
                    entry["class_name"] = k["class_name"]
                z = k.get("zone_name") or "未知区域"
                zone_counts[z] = zone_counts.get(z, 0) + 1

            total_world_kills = len(world_kills)
            class_breakdown = sorted(class_counts.values(), key=lambda x: (-x["kills"], x["class_token"]))
            for item in class_breakdown:
                item["pct"] = round(item["kills"] * 100.0 / total_world_kills, 1) if total_world_kills else 0.0

            hot_zones = [
                {"zone_name": z, "kills": cnt}
                for z, cnt in sorted(zone_counts.items(), key=lambda kv: (-kv[1], kv[0]))[:10]
            ]

            match_rows = [
                dict(r)
                for r in conn.execute(
                    """
                    SELECT occurred_at, bg_key, name, is_arena, won, elapsed_sec,
                           killing_blows, honorable_kills, deaths, honor, damage, healing
                    FROM pvp_matches
                    WHERE char_guid = ?
                    ORDER BY occurred_at DESC
                    """,
                    (char_guid,),
                ).fetchall()
            ]
            bg_wins = sum(1 for m in match_rows if m["won"] == 1)
            bg_losses = sum(1 for m in match_rows if m["won"] == 0)
            bg_decided = bg_wins + bg_losses
            bg_win_rate = round(bg_wins * 100.0 / bg_decided, 1) if bg_decided else 0.0

            duel_rows = [
                dict(r)
                for r in conn.execute(
                    """
                    SELECT occurred_at, opponent, class_token, class_name, opponent_level, won, zone_name
                    FROM pvp_duels
                    WHERE char_guid = ?
                    ORDER BY occurred_at DESC
                    """,
                    (char_guid,),
                ).fetchall()
            ]
            duel_wins = sum(1 for d in duel_rows if d["won"] == 1)
            duel_losses = len(duel_rows) - duel_wins
            duel_win_rate = round(duel_wins * 100.0 / len(duel_rows), 1) if duel_rows else 0.0

        return {
            "summary": {
                "lifetime_hk": lifetime_hk,
                "rank_number": rank_number,
                "rank_name": rank_name,
                "world_kills": total_world_kills,
                "bg_kills": len(bg_kills),
                "bg_matches": len(match_rows),
                "bg_wins": bg_wins,
                "bg_losses": bg_losses,
                "bg_win_rate": bg_win_rate,
                "duels_total": len(duel_rows),
                "duel_wins": duel_wins,
                "duel_losses": duel_losses,
                "duel_win_rate": duel_win_rate,
            },
            "world_class_breakdown": class_breakdown,
            "world_hot_zones": hot_zones,
            "recent_world_kills": world_kills[:30],
            "recent_matches": match_rows[:25],
            "recent_duels": duel_rows[:25],
        }

    def get_pets_and_stamps(self, char_guid: str) -> dict[str, Any]:
        """Return Hunter Pets roster & Wax-Seal Stamp progress for the character."""
        with self._conn() as conn:
            pets = [
                dict(r)
                for r in conn.execute(
                    """
                    SELECT pet_key, name, family, family_key, npc_id, level, min_level, max_level,
                           active_sec, kills_together, boss_kills_together, deaths, status,
                           tamed_zone, note, first_seen_at, last_seen_at
                    FROM hunter_pets
                    WHERE char_guid = ?
                    ORDER BY active_sec DESC, kills_together DESC
                    """,
                    (char_guid,),
                ).fetchall()
            ]
            for p in pets:
                p["active_hours"] = round((p.get("active_sec") or 0) / 3600.0, 2)

            stamps = [
                dict(r)
                for r in conn.execute(
                    """
                    SELECT stamp_id, tier, equipped
                    FROM stamp_progress
                    WHERE char_guid = ?
                    ORDER BY tier DESC, stamp_id ASC
                    """,
                    (char_guid,),
                ).fetchall()
            ]
        return {
            "pets": {
                "total": len(pets),
                "active_or_stabled": sum(1 for p in pets if p.get("status") != "retired"),
                "retired": sum(1 for p in pets if p.get("status") == "retired"),
                "total_hours": round(sum((p.get("active_sec") or 0) for p in pets) / 3600.0, 2),
                "roster": pets,
            },
            "stamps": {
                "unlocked_count": sum(1 for s in stamps if (s.get("tier") or 0) > 0),
                "total_stars": sum(int(s.get("tier") or 0) for s in stamps),
                "max_tier_count": sum(1 for s in stamps if (s.get("tier") or 0) >= 5),
                "equipped": [s["stamp_id"] for s in stamps if s.get("equipped")],
                "items": stamps,
            },
        }
