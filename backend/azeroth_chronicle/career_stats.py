"""Resolve lifetime counters using the same evidence as the in-game journal."""

from __future__ import annotations

import json
import re
import sqlite3
from datetime import datetime, timezone
from typing import Any

# Public KPI -> (GetStatistic ID, summary field, display label).
METRICS = {
    "quest_count": (98, "totalQuests", "任务"),
    "total_kills": (107, "totalKills", "击杀"),
    "total_deaths": (60, "totalDeaths", "阵亡"),
}
SOURCE_LABELS = {"server_snapshot": "官方快照", "tracked": "本地累计", "detail": "保留明细"}
Observation = tuple[int | None, int | None, str]


def parse_count(raw: Any) -> int | None:
    """Accept explicit zero and grouped digits, never a numeric prefix of bad input."""
    if isinstance(raw, str):
        text = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", raw).strip()
        text = text.replace("，", ",").replace("\xa0", " ").replace("\u202f", " ")
        if not re.fullmatch(r"[0-9]+|[0-9]{1,3}(?:[, ][0-9]{3})+", text):
            return None
        raw = text.replace(",", "").replace(" ", "")
        if len(raw) > 19:
            return None
        raw = int(raw)
    if type(raw) in (int, float) and 0 <= raw < 2**63 and int(raw) == raw:
        return int(raw)
    return None


def _lookup(table: Any, sid: int, default: Any = None) -> Any:
    if isinstance(table, dict):
        return table.get(sid, table.get(str(sid), default))
    if isinstance(table, list) and sid <= len(table):
        return table[sid - 1]  # The Lua parser emits a list for dense one-based tables.
    return default


def _observations(profile: dict, summary: dict) -> dict[str, Observation]:
    raw = profile.get("statMap")
    if not raw:  # Legacy saves only had a statistics list.
        rows = profile.get("statistics")
        if isinstance(rows, (dict, list)):
            items = rows.values() if isinstance(rows, dict) else rows
            raw = {str(r.get("id")): r.get("value") for r in items if isinstance(r, dict)}
    sync = profile.get("statSync")
    if not isinstance(sync, dict):
        sync = {}
    result = {}
    for key, (sid, field, _) in METRICS.items():
        official = parse_count(_lookup(raw, sid))
        # A retained ID can have an explicitly unknown timestamp (zero).
        # Profile refresh, file mtime and import time never date a statistic.
        ts = parse_count(_lookup(sync.get("retainedAt"), sid, sync.get("updatedAt")))
        verified = ""
        if official is not None and ts and ts <= 253402300799:  # last UTC second in year 9999
            verified = datetime.fromtimestamp(ts, timezone.utc).isoformat()
        result[key] = (official, parse_count(summary.get(field)), verified)
    return result


def _stored(conn: sqlite3.Connection, guid: str) -> dict[str, Observation]:
    rows = conn.execute(
        "SELECT metric, official, tracked, verified_at FROM career_stats WHERE char_guid = ?", (guid,)
    )
    result = {key: (official, tracked, verified) for key, official, tracked, verified in rows}
    if result:
        return result
    # Pre-upgrade databases already have the profile but did not persist summary counters.
    row = conn.execute("SELECT profile_json FROM server_profile WHERE char_guid = ?", (guid,)).fetchone()
    if row and row[0]:
        try:
            profile = json.loads(row[0])
        except ValueError:
            return {}
        if isinstance(profile, dict):
            return _observations(profile, {})
    return {}


def ingest_character(conn: sqlite3.Connection, guid: str, char: dict) -> None:
    prior = _stored(conn, guid)
    incoming = _observations(char.get("serverProfile") or {}, char.get("summary") or {})
    for key, (official, tracked, verified) in incoming.items():
        old, old_tracked, old_time = prior.get(key, (None, None, ""))
        if official is None or verified < old_time:
            official, verified = old, old_time
        if tracked is None:
            tracked = old_tracked
        conn.execute(
            """INSERT INTO career_stats (char_guid, metric, official, tracked, verified_at)
               VALUES (?, ?, ?, ?, ?)
               ON CONFLICT(char_guid, metric) DO UPDATE SET
                   official = excluded.official, tracked = excluded.tracked, verified_at = excluded.verified_at""",
            (guid, key, official, tracked, verified),
        )


def overview(conn: sqlite3.Connection, guid: str) -> tuple[dict[str, int], dict[str, dict]]:
    detail = conn.execute(
        """SELECT (SELECT COUNT(*) FROM quest_events WHERE char_guid = :guid) AS quest_count,
                  (SELECT COALESCE(SUM(kill_count), 0) FROM combat_stats WHERE char_guid = :guid) AS total_kills,
                  (SELECT COUNT(*) FROM death_records WHERE char_guid = :guid) AS total_deaths""",
        {"guid": guid},
    ).fetchone()
    stored = _stored(conn, guid)
    values, sources = {}, {}
    for key in METRICS:
        official, tracked, verified = stored.get(key, (None, None, ""))
        if official is not None:
            source, values[key] = "server_snapshot", official
        elif tracked is not None:
            source, values[key] = "tracked", tracked
        else:
            source, values[key] = "detail", detail[key]
        sources[key] = {
            "source": source, "official": official, "tracked": tracked,
            "detail": detail[key], "verified_at": verified,
        }
    return values, sources
