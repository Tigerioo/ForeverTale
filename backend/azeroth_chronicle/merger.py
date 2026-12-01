"""Multi-PC lossless CRDT-style merger and private Git sync for ForeverTale SavedVariables."""

from __future__ import annotations

import argparse
import copy
import math
import os
import platform
import shutil
import socket
import subprocess
import sys
from datetime import datetime
from pathlib import Path
from typing import Any

from .db import DEFAULT_DB_PATH
from .lua_parser import parse_saved_variables
from .sync import discover_saved_variables, sync_lua_file

DEFAULT_SYNC_REPO = Path.home() / ".forevertale-sync"


# ============================================================================
# 1. WoW-Compatible Lua SavedVariables Serializer
# ============================================================================

def _escape_lua_string(s: str) -> str:
    return (
        s.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
    )


def _format_lua_key(k: Any) -> str:
    if isinstance(k, int) and not isinstance(k, bool):
        return f"[{k}]"
    return f'["{_escape_lua_string(str(k))}"]'


def serialize_lua_value(val: Any, indent: int = 0) -> str:
    """Serialize Python primitives/lists/dicts into WoW SavedVariables Lua syntax."""
    if val is None:
        return "nil"
    if isinstance(val, bool):
        return "true" if val else "false"
    if isinstance(val, int):
        return str(val)
    if isinstance(val, float):
        if math.isnan(val) or math.isinf(val):
            return "0"
        return str(int(val)) if val.is_integer() else repr(val)
    if isinstance(val, str):
        return f'"{_escape_lua_string(val)}"'

    pad = "\t" * indent
    inner_pad = "\t" * (indent + 1)

    if isinstance(val, list):
        if not val:
            return "{}"
        lines = ["{"]
        for item in val:
            lines.append(f"{inner_pad}{serialize_lua_value(item, indent + 1)},")
        lines.append(f"{pad}}}")
        return "\n".join(lines)

    if isinstance(val, dict):
        if not val:
            return "{}"
        lines = ["{"]
        # Sort deterministically: integer keys first, then string keys
        int_keys = sorted([k for k in val.keys() if isinstance(k, int) and not isinstance(k, bool)])
        other_keys = sorted([k for k in val.keys() if not (isinstance(k, int) and not isinstance(k, bool))], key=str)
        for k in int_keys + other_keys:
            v = val[k]
            if v is None:
                continue
            lines.append(f"{inner_pad}{_format_lua_key(k)} = {serialize_lua_value(v, indent + 1)},")
        lines.append(f"{pad}}}")
        return "\n".join(lines)

    return f'"{_escape_lua_string(str(val))}"'


def dump_saved_variables(db_dict: dict[str, Any], var_name: str = "ForeverTaleDB") -> str:
    """Render a full WoW SavedVariables .lua file."""
    return f"\n{var_name} = {serialize_lua_value(db_dict, 0)}\n"


# ============================================================================
# 2. Lossless Multi-Device Character & Account Merger
# ============================================================================

def _as_list(val: Any) -> list[dict[str, Any]]:
    if isinstance(val, list):
        return [x for x in val if isinstance(x, dict)]
    if isinstance(val, dict):
        # Lua arrays with sparse integer keys parse as dicts
        items = []
        for k in sorted(val.keys(), key=lambda x: (0, x) if isinstance(x, int) else (1, str(x))):
            if isinstance(val[k], dict):
                items.append(val[k])
        return items
    return []


def _latest_char_timestamp(char_data: dict[str, Any]) -> int:
    ts = int((char_data.get("meta") or {}).get("createdAt") or 0)
    for s in _as_list(char_data.get("sessions")):
        ts = max(ts, int(s.get("logoutAt") or s.get("loginAt") or 0))
    for g in _as_list(char_data.get("goldLedger")):
        ts = max(ts, int(g.get("recordedAt") or 0))
    for m in _as_list(char_data.get("milestones")):
        ts = max(ts, int(m.get("occurredAt") or 0))
    for zs in _as_list(char_data.get("zoneSessions")):
        ts = max(ts, int(zs.get("leftAt") or zs.get("enteredAt") or 0))
    return ts


def _merge_event_list(
    lists: list[list[dict[str, Any]]],
    key_fn,
    sort_key_fn,
    conflict_resolver=None,
    renumber_id: bool = True,
) -> list[dict[str, Any]]:
    merged: dict[Any, dict[str, Any]] = {}
    for lst in lists:
        for row in lst:
            k = key_fn(row)
            if k not in merged:
                merged[k] = copy.deepcopy(row)
            elif conflict_resolver is not None:
                merged[k] = conflict_resolver(merged[k], row)
    result = sorted(merged.values(), key=sort_key_fn)
    if renumber_id:
        for idx, row in enumerate(result, start=1):
            if "id" in row:
                row["id"] = idx
    return result


def _merge_character(bundles: list[dict[str, Any]]) -> dict[str, Any]:
    # Sort bundles oldest -> newest so latest metadata/money naturally wins
    ordered = sorted(bundles, key=_latest_char_timestamp)
    newest = ordered[-1]

    # 1. Meta (latest wins, preserve earliest createdAt)
    meta = copy.deepcopy(newest.get("meta") or {})
    created_candidates = [int((b.get("meta") or {}).get("createdAt") or 0) for b in ordered]
    non_zero_created = [c for c in created_candidates if c > 0]
    if non_zero_created:
        meta["createdAt"] = min(non_zero_created)

    # 2. Append-only event streams (semantic fingerprint dedupe)
    sessions = _merge_event_list(
        [_as_list(b.get("sessions")) for b in ordered],
        key_fn=lambda r: str(r.get("sessionId") or f"{r.get('loginAt')}-{r.get('startLevel')}"),
        sort_key_fn=lambda r: int(r.get("loginAt") or 0),
        conflict_resolver=lambda a, b: {
            **a,
            "logoutAt": max(int(a.get("logoutAt") or 0), int(b.get("logoutAt") or 0)),
            "activeSeconds": max(int(a.get("activeSeconds") or 0), int(b.get("activeSeconds") or 0)),
            **(
                {"afkSeconds": max(int(a.get("afkSeconds") or 0), int(b.get("afkSeconds") or 0))}
                if ("afkSeconds" in a or "afkSeconds" in b)
                else {}
            ),
            "endLevel": max(int(a.get("endLevel") or 1), int(b.get("endLevel") or 1)),
        },
        renumber_id=False,
    )

    level_history = _merge_event_list(
        [_as_list(b.get("levelHistory")) for b in ordered],
        key_fn=lambda r: int(r.get("level") or 0),
        sort_key_fn=lambda r: int(r.get("level") or 0),
        conflict_resolver=lambda a, b: b if int(b.get("levelPlayedSec") or 0) >= int(a.get("levelPlayedSec") or 0) else a,
        renumber_id=False,
    )

    zone_sessions = _merge_event_list(
        [_as_list(b.get("zoneSessions")) for b in ordered],
        key_fn=lambda r: (
            str(r.get("sessionId") or ""),
            int(r.get("mapId") or 0),
            int(r.get("enteredAt") or 0),
            int(r.get("level") or 1),
        ),
        sort_key_fn=lambda r: int(r.get("enteredAt") or 0),
        conflict_resolver=lambda a, b: {
            **a,
            "leftAt": max(int(a.get("leftAt") or 0), int(b.get("leftAt") or 0)),
            "activeSeconds": max(int(a.get("activeSeconds") or 0), int(b.get("activeSeconds") or 0)),
        },
    )

    quest_events = _merge_event_list(
        [_as_list(b.get("questEvents")) for b in ordered],
        key_fn=lambda r: (int(r.get("questId") or 0), int(r.get("turnedInAt") or 0)),
        sort_key_fn=lambda r: int(r.get("turnedInAt") or 0),
    )

    death_records = _merge_event_list(
        [_as_list(b.get("deathRecords")) for b in ordered],
        key_fn=lambda r: (int(r.get("diedAt") or 0), str(r.get("killerName") or "")),
        sort_key_fn=lambda r: int(r.get("diedAt") or 0),
    )

    gold_ledger = _merge_event_list(
        [_as_list(b.get("goldLedger")) for b in ordered],
        key_fn=lambda r: (
            int(r.get("recordedAt") or 0),
            str(r.get("category") or "other"),
            int(r.get("deltaCopper") or 0),
        ),
        sort_key_fn=lambda r: int(r.get("recordedAt") or 0),
    )

    milestones = _merge_event_list(
        [_as_list(b.get("milestones")) for b in ordered],
        key_fn=lambda r: (
            str(r.get("type") or ""),
            int(r.get("occurredAt") or 0),
            str(r.get("title") or ""),
        ),
        sort_key_fn=lambda r: int(r.get("occurredAt") or 0),
    )

    flight_records = _merge_event_list(
        [_as_list(b.get("flightRecords")) for b in ordered],
        key_fn=lambda r: (
            int(r.get("startedAt") or 0),
            str(r.get("fromZone") or ""),
            str(r.get("toZone") or ""),
        ),
        sort_key_fn=lambda r: int(r.get("startedAt") or 0),
    )

    legacy_unlocks = _merge_event_list(
        [_as_list(b.get("legacyUnlocks")) for b in ordered],
        key_fn=lambda r: (int(r.get("achievementId") or 0), str(r.get("name") or "")),
        sort_key_fn=lambda r: int(r.get("unlockedAt") or 0),
    )

    gear_history = _merge_event_list(
        [_as_list(b.get("gearHistory")) for b in ordered],
        key_fn=lambda r: (
            int(r.get("occurredAt") or 0),
            int(r.get("slotId") or 0),
            int(r.get("itemId") or 0),
        ),
        sort_key_fn=lambda r: int(r.get("occurredAt") or 0),
    )

    # 3. Combat stats (idempotent max per date|level|map|npc key)
    combat_stats: dict[str, int] = {}
    for b in ordered:
        cs = b.get("combatStats")
        if isinstance(cs, dict):
            for k, v in cs.items():
                combat_stats[str(k)] = max(combat_stats.get(str(k), 0), int(v or 0))

    # 4. Party companions (max seconds & latest seen)
    party_time: dict[str, dict[str, Any]] = {}
    for b in ordered:
        pt = b.get("partyTime")
        if isinstance(pt, dict):
            for name, rec in pt.items():
                if not isinstance(rec, dict):
                    continue
                cur = party_time.get(name)
                if not cur:
                    party_time[name] = copy.deepcopy(rec)
                else:
                    cur["seconds"] = max(int(cur.get("seconds") or 0), int(rec.get("seconds") or 0))
                    cur["lastSeen"] = max(int(cur.get("lastSeen") or 0), int(rec.get("lastSeen") or 0))
                    if rec.get("className"):
                        cur["className"] = rec["className"]

    # 5. Legacy snapshot (monotonic progress per achievementId)
    legacy_map: dict[int, dict[str, Any]] = {}
    for b in ordered:
        for lc in _as_list(b.get("legacySnapshot")):
            aid = int(lc.get("id") or 0)
            if aid <= 0:
                continue
            cur = legacy_map.get(aid)
            if not cur:
                legacy_map[aid] = copy.deepcopy(lc)
            else:
                done = bool(cur.get("completed")) or bool(lc.get("completed"))
                cur_v = max(int(cur.get("cur") or 0), int(lc.get("cur") or 0))
                max_v = max(int(cur.get("max") or 1), int(lc.get("max") or 1))
                cur["completed"] = done
                cur["cur"] = max_v if done else cur_v
                cur["max"] = max_v
                cur["pct"] = 100 if done else max(int(cur.get("pct") or 0), int(lc.get("pct") or 0))
                if done:
                    cur["missing"] = []
                elif int(lc.get("cur") or 0) >= int(cur.get("cur") or 0) and lc.get("missing") is not None:
                    cur["missing"] = copy.deepcopy(lc.get("missing"))
                if lc.get("earnedDate"):
                    cur["earnedDate"] = lc["earnedDate"]
    legacy_snapshot = [legacy_map[k] for k in sorted(legacy_map.keys())]

    # 6. Armory snapshot (monotonic collected/total per category)
    armory_cats: dict[int, dict[str, Any]] = {}
    armory_updated = 0
    for b in ordered:
        snap = b.get("armorySnapshot")
        if isinstance(snap, dict):
            armory_updated = max(armory_updated, int(snap.get("updatedAt") or 0))
            for cat in _as_list(snap.get("categories")):
                cid = int(cat.get("id") or 0)
                if cid <= 0:
                    continue
                cur = armory_cats.get(cid)
                if not cur:
                    armory_cats[cid] = copy.deepcopy(cat)
                else:
                    col = max(int(cur.get("collected") or 0), int(cat.get("collected") or 0))
                    tot = max(int(cur.get("total") or 0), int(cat.get("total") or 0))
                    cur["collected"] = col
                    cur["total"] = tot
                    cur["pct"] = int(round((col / tot) * 100)) if tot > 0 else 0
    armory_snapshot: dict[str, Any] = {}
    if armory_cats:
        cat_list = [armory_cats[k] for k in sorted(armory_cats.keys())]
        armory_snapshot = {
            "updatedAt": armory_updated,
            "weaponCollected": sum(int(c["collected"]) for c in cat_list if c.get("isWeapon")),
            "weaponTotal": sum(int(c["total"]) for c in cat_list if c.get("isWeapon")),
            "armorCollected": sum(int(c["collected"]) for c in cat_list if not c.get("isWeapon")),
            "armorTotal": sum(int(c["total"]) for c in cat_list if not c.get("isWeapon")),
            "categories": cat_list,
        }

    # 7. Gear catalog (per itemId lifetime & level span)
    gear_catalog: dict[int, dict[str, Any]] = {}
    for b in ordered:
        gc = b.get("gearCatalog")
        if isinstance(gc, dict):
            for k_raw, rec in gc.items():
                if not isinstance(rec, dict):
                    continue
                iid = int(rec.get("itemId") or k_raw or 0)
                if iid <= 0:
                    continue
                cur = gear_catalog.get(iid)
                if not cur:
                    gear_catalog[iid] = copy.deepcopy(rec)
                else:
                    cur["equippedSec"] = max(int(cur.get("equippedSec") or 0), int(rec.get("equippedSec") or 0))
                    cur["killsWith"] = max(int(cur.get("killsWith") or 0), int(rec.get("killsWith") or 0))
                    cur["minLevel"] = min(int(cur.get("minLevel") or 999), int(rec.get("minLevel") or 999))
                    cur["maxLevel"] = max(int(cur.get("maxLevel") or 0), int(rec.get("maxLevel") or 0))
                    cur["firstSeenAt"] = min(
                        int(cur.get("firstSeenAt") or 10**12),
                        int(rec.get("firstSeenAt") or 10**12),
                    )
                    cur["lastSeenAt"] = max(int(cur.get("lastSeenAt") or 0), int(rec.get("lastSeenAt") or 0))
                    if rec.get("link"):
                        cur["link"] = rec["link"]

    # 7B. Server-side Career Profile (reputations, professions, PvP, collections, completed quests)
    server_profile: dict[str, Any] = {}
    sp_updated = 0
    sp_quests = 0
    sp_reps: dict[int, dict[str, Any]] = {}
    sp_profs: dict[str, dict[str, Any]] = {}
    sp_recipes: dict[str, int] = {}
    sp_pvp = {"lifetimeHK": 0, "rankNumber": 0, "rankName": "无军衔", "rankProgress": 0}
    sp_collections: dict[str, dict[str, Any]] = {}
    sp_stats: dict[int, dict[str, Any]] = {}
    sp_stat_map: dict[int, Any] = {}
    sp_bosses: dict[int, dict[str, Any]] = {}
    sp_snapshots: dict[str, Any] = {}
    for b in ordered:
        sp = b.get("serverProfile")
        if not isinstance(sp, dict) or not sp:
            continue
        sp_updated = max(sp_updated, int(sp.get("updatedAt") or 0))
        sp_quests = max(sp_quests, int(sp.get("completedQuestsTotal") or 0))
        for r in _as_list(sp.get("reputations")):
            rid = int(r.get("id") or 0)
            if rid <= 0:
                continue
            cur = sp_reps.get(rid)
            if not cur or int(r.get("value") or 0) >= int(cur.get("value") or 0):
                sp_reps[rid] = copy.deepcopy(r)
        for pr in _as_list(sp.get("professions")):
            nm = str(pr.get("name") or "")
            if not nm:
                continue
            cur = sp_profs.get(nm)
            if not cur or int(pr.get("rank") or 0) >= int(cur.get("rank") or 0):
                sp_profs[nm] = copy.deepcopy(pr)
        rc = sp.get("recipeCounts")
        if isinstance(rc, dict):
            for k_rc, v_rc in rc.items():
                sp_recipes[str(k_rc)] = max(sp_recipes.get(str(k_rc), 0), int(v_rc or 0))
        pvp = sp.get("pvp")
        if isinstance(pvp, dict):
            sp_pvp["lifetimeHK"] = max(sp_pvp["lifetimeHK"], int(pvp.get("lifetimeHK") or 0))
            if int(pvp.get("rankNumber") or 0) >= sp_pvp["rankNumber"]:
                sp_pvp["rankNumber"] = int(pvp.get("rankNumber") or 0)
                if pvp.get("rankName"):
                    sp_pvp["rankName"] = str(pvp["rankName"])
                sp_pvp["rankProgress"] = int(pvp.get("rankProgress") or 0)
        cols = sp.get("collections")
        if isinstance(cols, dict):
            for ckey in ("mounts", "pets", "toys"):
                cval = cols.get(ckey)
                if isinstance(cval, dict):
                    prev = sp_collections.get(ckey)
                    if not prev or int(cval.get("collected") or 0) >= int(prev.get("collected") or 0):
                        sp_collections[ckey] = copy.deepcopy(cval)
        for st in _as_list(sp.get("statistics")):
            sid = int(st.get("id") or 0)
            if sid > 0:
                sp_stats[sid] = copy.deepcopy(st)
        sm = sp.get("statMap")
        if isinstance(sm, dict):
            for sk, sv in sm.items():
                try:
                    sp_stat_map[int(sk)] = sv
                except (ValueError, TypeError):
                    pass
        for bs in _as_list(sp.get("bosses")):
            bid = int(bs.get("id") or 0)
            if bid <= 0:
                continue
            cur = sp_bosses.get(bid)
            if not cur or int(bs.get("kills") or 0) >= int(cur.get("kills") or 0):
                sp_bosses[bid] = copy.deepcopy(bs)
        snaps = sp.get("statSnapshots")
        if isinstance(snaps, dict) and snaps:
            sp_snapshots = copy.deepcopy(snaps)

    if sp_updated > 0 or sp_quests > 0 or sp_reps or sp_profs or sp_bosses:
        for nm, pr in sp_profs.items():
            pr["recipesKnown"] = max(int(pr.get("recipesKnown") or 0), sp_recipes.get(nm, 0))
        server_profile = {
            "updatedAt": sp_updated,
            "completedQuestsTotal": sp_quests,
            "reputations": sorted(sp_reps.values(), key=lambda x: (-int(x.get("standing") or 0), -int(x.get("value") or 0), str(x.get("name") or ""))),
            "professions": [sp_profs[k] for k in sorted(sp_profs.keys())],
            "recipeCounts": sp_recipes,
            "pvp": sp_pvp,
            "collections": sp_collections,
            "statistics": [sp_stats[k] for k in sorted(sp_stats.keys())],
            "statMap": sp_stat_map,
            "bosses": sorted(sp_bosses.values(), key=lambda x: (0 if int(x.get("kills") or 0) > 0 else 1, int(x.get("order") or 999), int(x.get("id") or 0))),
            "statSnapshots": sp_snapshots,
        }

    # 7C. Personal Goals (newest active + union completed history)
    goals_history_map: dict[tuple[Any, ...], dict[str, Any]] = {}
    newest_goals = copy.deepcopy(newest.get("goals") or {})
    for b in ordered:
        gb = b.get("goals")
        if not isinstance(gb, dict):
            continue
        for h in _as_list(gb.get("history")):
            key = (int(h.get("completedAt") or 0), str(h.get("kind") or ""), str(h.get("title") or ""))
            goals_history_map[key] = copy.deepcopy(h)
    merged_goals = {
        "active": newest_goals.get("active"),
        "hudDisplay": newest_goals.get("hudDisplay", True),
        "history": sorted(goals_history_map.values(), key=lambda x: int(x.get("completedAt") or 0)),
    }

    # 7D. PvP Rivals Ledger (enemy-faction players — union by lowercase key, monotonic W/L)
    merged_rivals: dict[str, dict[str, Any]] = {}
    for b in ordered:
        rb = b.get("rivals")
        if not isinstance(rb, dict):
            continue
        for rkey_raw, rec in rb.items():
            if not isinstance(rec, dict) or not rec.get("name"):
                continue
            rkey = str(rkey_raw).lower()
            cur = merged_rivals.get(rkey)
            if not cur:
                merged_rivals[rkey] = copy.deepcopy(rec)
            else:
                cur["kills"] = max(int(cur.get("kills") or 0), int(rec.get("kills") or 0))
                cur["deaths"] = max(int(cur.get("deaths") or 0), int(rec.get("deaths") or 0))
                cur["firstSeenAt"] = min(
                    int(cur.get("firstSeenAt") or 10**12),
                    int(rec.get("firstSeenAt") or 10**12),
                )
                if int(rec.get("lastSeenAt") or 0) >= int(cur.get("lastSeenAt") or 0):
                    cur["lastSeenAt"] = int(rec.get("lastSeenAt") or 0)
                    if rec.get("lastZone"):
                        cur["lastZone"] = rec["lastZone"]
                if int(rec.get("level") or 0) > int(cur.get("level") or 0):
                    cur["level"] = int(rec["level"])
                for fld in ("classToken", "className", "race", "guild", "note"):
                    if rec.get(fld):
                        cur[fld] = rec[fld]
                cur["manual"] = bool(cur.get("manual")) or bool(rec.get("manual"))

    # 8. Summary reconciliation (monotonic maxima + latest balance)
    newest_sum = copy.deepcopy(newest.get("summary") or {})
    boss_first_kills: dict[str, int] = {}
    level_zone_seconds: dict[str, int] = {}
    for b in ordered:
        s = b.get("summary") or {}
        for bk, bv in (s.get("bossFirstKills") or {}).items():
            boss_first_kills[str(bk)] = max(boss_first_kills.get(str(bk), 0), int(bv or 0))
        for zk, zv in (s.get("levelZoneSeconds") or {}).items():
            level_zone_seconds[str(zk)] = max(level_zone_seconds.get(str(zk), 0), int(zv or 0))

    max_level = max([int((b.get("summary") or {}).get("currentLevel") or 1) for b in ordered])
    total_played = max([int((b.get("summary") or {}).get("totalPlayedSec") or 0) for b in ordered])
    level_played = max(
        [
            int((b.get("summary") or {}).get("levelPlayedSec") or 0)
            for b in ordered
            if int((b.get("summary") or {}).get("currentLevel") or 1) == max_level
        ]
        or [0]
    )
    summary = {
        **newest_sum,
        "currentLevel": max_level,
        "totalPlayedSec": total_played,
        "levelPlayedSec": level_played,
        "totalKills": max(
            max([int((b.get("summary") or {}).get("totalKills") or 0) for b in ordered]),
            sum(combat_stats.values()),
        ),
        "totalDeaths": max(
            max([int((b.get("summary") or {}).get("totalDeaths") or 0) for b in ordered]),
            len(death_records),
        ),
        "totalQuests": max(
            max([int((b.get("summary") or {}).get("totalQuests") or 0) for b in ordered]),
            len(quest_events),
        ),
        "totalFlights": max(
            max([int((b.get("summary") or {}).get("totalFlights") or 0) for b in ordered]),
            len(flight_records),
        ),
        "totalFlightSeconds": max(
            max([int((b.get("summary") or {}).get("totalFlightSeconds") or 0) for b in ordered]),
            sum(int(fl.get("durationSec") or 0) for fl in flight_records),
        ),
        "highestGoldSeen": max([int((b.get("summary") or {}).get("highestGoldSeen") or 0) for b in ordered]),
        "highestItemQualitySeen": max(
            [int((b.get("summary") or {}).get("highestItemQualitySeen") or 0) for b in ordered]
        ),
        "legacyTotal": max(
            max([int((b.get("summary") or {}).get("legacyTotal") or 0) for b in ordered]),
            len(legacy_snapshot),
        ),
        "legacyCompleted": max(
            max([int((b.get("summary") or {}).get("legacyCompleted") or 0) for b in ordered]),
            sum(1 for x in legacy_snapshot if x.get("completed")),
        ),
        "bossFirstKills": boss_first_kills,
        "levelZoneSeconds": level_zone_seconds,
    }

    max_next_id = max(
        [int(b.get("nextEventId") or 1) for b in ordered]
        + [
            len(zone_sessions) + 1,
            len(quest_events) + 1,
            len(death_records) + 1,
            len(gold_ledger) + 1,
            len(milestones) + 1,
            len(flight_records) + 1,
            len(legacy_unlocks) + 1,
            len(gear_history) + 1,
        ]
    )

    return {
        "meta": meta,
        "nextEventId": max_next_id,
        "summary": summary,
        "sessions": sessions,
        "levelHistory": level_history,
        "zoneSessions": zone_sessions,
        "questEvents": quest_events,
        "combatStats": combat_stats,
        "deathRecords": death_records,
        "goldLedger": gold_ledger,
        "milestones": milestones,
        "partyTime": party_time,
        "flightRecords": flight_records,
        "legacySnapshot": legacy_snapshot,
        "legacyUnlocks": legacy_unlocks,
        "gearCatalog": gear_catalog,
        "gearHistory": gear_history,
        "armorySnapshot": armory_snapshot,
        "serverProfile": server_profile,
        "goals": merged_goals,
        "rivals": merged_rivals,
    }


def merge_saved_variables_dicts(dbs: list[dict[str, Any]]) -> dict[str, Any]:
    """Merge multiple ForeverTaleDB / AzerothChronicleDB dictionaries losslessly."""
    valid = [d for d in dbs if isinstance(d, dict)]
    if not valid:
        return {"schemaVersion": 5, "addonVersion": "0.9.0", "settings": {}, "characters": {}}

    merged_settings: dict[str, Any] = {}
    max_schema = 5
    addon_ver = "0.9.0"
    char_groups: dict[str, list[dict[str, Any]]] = {}

    for d in valid:
        max_schema = max(max_schema, int(d.get("schemaVersion") or 0))
        if d.get("addonVersion"):
            addon_ver = str(d["addonVersion"])
        if isinstance(d.get("settings"), dict):
            merged_settings.update(d["settings"])
        chars = d.get("characters")
        if isinstance(chars, dict):
            for guid, cdata in chars.items():
                if isinstance(cdata, dict):
                    char_groups.setdefault(str(guid), []).append(cdata)

    merged_chars = {guid: _merge_character(bundles) for guid, bundles in char_groups.items()}
    return {
        "schemaVersion": max_schema,
        "addonVersion": addon_ver,
        "settings": merged_settings,
        "characters": merged_chars,
    }


def load_db_from_lua_file(path: Path) -> dict[str, Any] | None:
    raw = path.read_text(encoding="utf-8", errors="ignore")
    parsed = parse_saved_variables(raw)
    root = parsed.get("ForeverTaleDB") or parsed.get("AzerothChronicleDB")
    return root if isinstance(root, dict) else None


# ============================================================================
# 3. WoW Running Safety Check & Private Git Sync Orchestrator
# ============================================================================

def is_wow_running() -> bool:
    """Return True if World of Warcraft appears to be running (prevents clobbered write-back)."""
    system = platform.system().lower()
    try:
        if system == "darwin":
            res = subprocess.run(["pgrep", "-f", "World of Warcraft"], capture_output=True, text=True)
            return res.returncode == 0
        if system == "windows":
            res = subprocess.run(["tasklist", "/FI", "IMAGENAME eq WowClassic.exe"], capture_output=True, text=True)
            return "WowClassic.exe" in res.stdout or "Wow.exe" in res.stdout
    except Exception:  # noqa: BLE001
        return False
    return False


def _run_git(repo_dir: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", "-C", str(repo_dir), *args],
        capture_output=True,
        text=True,
        check=check,
    )


def _sanitize_device_name(name: str) -> str:
    cleaned = "".join(ch if (ch.isalnum() or ch in "-_") else "-" for ch in name.strip())
    return cleaned.strip("-") or "device"


def sync_multi_pc(
    sync_dir: Path = DEFAULT_SYNC_REPO,
    lua_path: Path | None = None,
    device_name: str | None = None,
    use_git: bool = False,
    write_back: bool = True,
    force_while_running: bool = False,
    db_path: Path = DEFAULT_DB_PATH,
) -> dict[str, Any]:
    """Run one complete bidirectional multi-PC lossless sync cycle."""
    sync_dir = sync_dir.expanduser().resolve()
    snap_dir = sync_dir / "snapshots"
    merged_dir = sync_dir / "merged"
    snap_dir.mkdir(parents=True, exist_ok=True)
    merged_dir.mkdir(parents=True, exist_ok=True)

    dev = _sanitize_device_name(device_name or socket.gethostname())

    if use_git:
        if not (sync_dir / ".git").exists():
            raise RuntimeError(
                f"同步目录 {sync_dir} 尚未初始化为 Git 仓库。请先 clone 你的私有仓库到该目录，或去掉 --git 使用本地目录模式。"
            )
        pull = _run_git(sync_dir, "pull", "--rebase", "--autostash", check=False)
        ignorable_pull_msgs = (
            "no tracking information",
            "couldn't find remote ref",
            "no such ref was fetched",
            "does not have any commits yet",
        )
        if pull.returncode != 0 and not any(m in pull.stderr for m in ignorable_pull_msgs):
            raise RuntimeError(f"git pull 失败：{pull.stderr.strip()}")

    # 1. Discover local SavedVariables
    if lua_path is None:
        discovered = discover_saved_variables()
        if not discovered:
            raise RuntimeError("未在本机找到 ForeverTale.lua 或 AzerothChronicle.lua，请先至少运行一次游戏或用 --lua-path 指定。")
        lua_path = discovered[0]
    lua_path = lua_path.expanduser().resolve()

    # 2. Save this machine's snapshot under snapshots/<device>.lua (never overwrites other PCs)
    local_snap = snap_dir / f"{dev}.lua"
    shutil.copy2(lua_path, local_snap)

    # 3. Load and merge ALL device snapshots + previous merged master
    dbs: list[dict[str, Any]] = []
    sources: list[str] = []
    merged_master = merged_dir / "ForeverTale.lua"
    if merged_master.exists():
        d = load_db_from_lua_file(merged_master)
        if d:
            dbs.append(d)
            sources.append("merged/ForeverTale.lua")

    for sf in sorted(snap_dir.glob("*.lua")):
        d = load_db_from_lua_file(sf)
        if d:
            dbs.append(d)
            sources.append(f"snapshots/{sf.name}")

    merged_db = merge_saved_variables_dicts(dbs)
    rendered_lua = dump_saved_variables(merged_db, "ForeverTaleDB")
    merged_master.write_text(rendered_lua, encoding="utf-8")

    # 4. Write merged master back to local WoW SavedVariables (with backup + running check)
    wrote_back = False
    skipped_reason = ""
    if write_back:
        if is_wow_running() and not force_while_running:
            skipped_reason = "检测到魔兽世界正在运行，已跳过写回本地 WTF（合并总档已保存，退出游戏后再运行一次即可安全写回）。"
        else:
            backup = lua_path.with_suffix(".lua.bak")
            shutil.copy2(lua_path, backup)
            target_lua = lua_path.with_name("ForeverTale.lua")
            tmp_target = target_lua.with_suffix(".lua.tmp")
            tmp_target.write_text(rendered_lua, encoding="utf-8")
            os.replace(tmp_target, target_lua)
            wrote_back = True

    # 5. Update local SQLite DB from merged master
    sqlite_summary = sync_lua_file(merged_master, db_path)

    # 6. Commit & push to private Git repo
    git_pushed = False
    if use_git:
        _run_git(sync_dir, "add", "snapshots", "merged")
        status = _run_git(sync_dir, "status", "--porcelain")
        if status.stdout.strip():
            stamp = datetime.now().strftime("%Y-%m-%d %H:%M")
            _run_git(sync_dir, "commit", "-m", f"sync({dev}): ForeverTale multi-PC merge ({stamp})")
            push = _run_git(sync_dir, "push", "-u", "origin", "HEAD", check=False)
            if push.returncode == 0:
                git_pushed = True
            else:
                raise RuntimeError(f"git push 失败：{push.stderr.strip()}")

    return {
        "device": dev,
        "sync_dir": str(sync_dir),
        "sources_merged": sources,
        "characters": len(merged_db.get("characters") or {}),
        "wrote_back": wrote_back,
        "skipped_reason": skipped_reason,
        "git_pushed": git_pushed,
        "sqlite_synced": len(sqlite_summary),
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="ForeverTale multi-PC lossless merger & private Git synchronizer."
    )
    parser.add_argument("--repo", type=Path, default=DEFAULT_SYNC_REPO, help="Sync directory or private Git repo path")
    parser.add_argument("--lua-path", type=Path, default=None, help="Explicit path to local ForeverTale.lua")
    parser.add_argument("--device", default=None, help="Device label (defaults to machine hostname)")
    parser.add_argument("--git", action="store_true", help="Auto git pull before merge and git commit/push after merge")
    parser.add_argument("--no-write-back", action="store_true", help="Do not write merged Lua back to local WoW WTF")
    parser.add_argument("--force", action="store_true", help="Allow write-back even if WoW appears to be running")
    parser.add_argument("--db", type=Path, default=DEFAULT_DB_PATH, help="Local SQLite DB path")
    args = parser.parse_args()

    try:
        res = sync_multi_pc(
            sync_dir=args.repo,
            lua_path=args.lua_path,
            device_name=args.device,
            use_git=args.git,
            write_back=not args.no_write_back,
            force_while_running=args.force,
            db_path=args.db,
        )
    except Exception as exc:  # noqa: BLE001
        print(f"[ForeverTale Sync] 错误：{exc}", file=sys.stderr)
        sys.exit(1)

    print(f"[ForeverTale Sync] 设备：{res['device']} | 已合并 {len(res['sources_merged'])} 份快照 | 共 {res['characters']} 个角色")
    if res["wrote_back"]:
        print("[ForeverTale Sync] 已安全写回本机游戏 ForeverTale.lua（原档已备份为 .bak）")
    elif res["skipped_reason"]:
        print(f"[ForeverTale Sync] 提示：{res['skipped_reason']}")
    if args.git:
        print("[ForeverTale Sync] 私有 Git 仓库同步：" + ("已推送最新快照" if res["git_pushed"] else "无新增变更"))


if __name__ == "__main__":
    main()
