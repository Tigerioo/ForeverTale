"""Multi-PC lossless CRDT-style merger and private Git sync for ForeverTale SavedVariables."""

from __future__ import annotations

import argparse
import copy
import math
import os
import platform
import socket
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path
from typing import Any, Callable, Iterator

from . import __version__, career_stats, gold
from .db import (
    DEFAULT_DB_PATH,
    death_revision,
    extract_death_record_row,
    extract_flight_record_row,
    extract_gear_catalog_entry,
    extract_gold_row,
    extract_heritage_entries,
    extract_milestone_row,
    extract_party_companion,
    extract_quest_event_row,
    extract_rolled_up_gold_categories,
    extract_zone_session_row,
    gold_history,
)
from .saved_variables import MAX_UNIX_SECONDS, identify_legacy_notes, latest_char_timestamp, note_key, parse_journal
from .sync import discover_saved_variables, sync_lua_file

DEFAULT_SYNC_REPO = Path.home() / ".forevertale-sync"
DEFAULT_MAX_ROLLING_BACKUPS = 20

_ORIGIN_PRIORITY: dict[str, int] = {
    "baseline": 1,
    "equip": 2,
    "loot": 3,
    "boss": 4,
    "quest": 4,
    "craft": 4,
}

# Mirrors GEAR_LONG_TO_SHORT in Core.lua. Convert before combining schemas so
# a v8 row can still recover a missing slot or origin from a v7 device.
_GEAR_SHORT = {
    "itemId": "id", "name": "n", "quality": "q", "itemLevel": "il", "slotId": "sl",
    "slotName": "sn", "equipType": "et", "icon": "ic", "link": "lk",
    "equippedSec": "es", "killsWith": "kw", "firstLevel": "fl", "maxLevel": "ml",
    "minLevel": "mn", "firstSeenAt": "fs", "lastSeenAt": "ls", "firstZone": "fz",
    "isWeapon": "iw", "originType": "ot", "originZone": "oz", "originSource": "os",
}
_GEAR_LONG = {short: long for long, short in _GEAR_SHORT.items()}

_KNOWN_CHAR_KEYS: frozenset[str] = frozenset(
    {
        "meta",
        "nextEventId",
        "summary",
        "sessions",
        "levelHistory",
        "zoneSessions",
        "questEvents",
        "combatStats",
        "deathRecords",
        "goldLedger",
        "milestones",
        "deletedNotes",
        "partyTime",
        "flightRecords",
        "legacySnapshot",
        "legacyUnlocks",
        "gearCatalog",
        "gearHistory",
        "armorySnapshot",
        "serverProfile",
        "goals",
        "rivals",
        "levelSnapshots",
        "equippedStamps",
        "stampTiers",
        "charSheet",
        "recentLootOrigins",
        "exploreState",
        "rolledUpGold",
        "zoneTimeTotals",
        "pvpData",
        "hunterPets",
        "dungeonStats",
    }
)

_KNOWN_ROOT_KEYS: frozenset[str] = frozenset(
    {
        "schemaVersion",
        "addonVersion",
        "settings",
        "characters",
        "savedOutfits",
        "auditReport",
        "accountHeritage",
        "accountHeritageCats",
        "flightDurations",
        "hunterPetDiscoveries",
        "instanceEntries",
    }
)

_KNOWN_SERVER_PROFILE_KEYS: frozenset[str] = frozenset(
    {
        "updatedAt",
        "completedQuestsTotal",
        "reputations",
        "professions",
        "recipeCounts",
        "pvp",
        "collections",
        "statistics",
        "statMap",
        "statSync",
        "bosses",
        "statSnapshots",
    }
)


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


def _is_empty_value(val: Any) -> bool:
    return val is None or val == "" or val == [] or val == {}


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


def _as_str_list(val: Any) -> list[str]:
    raw: list[Any] = []
    if isinstance(val, list):
        raw = val
    elif isinstance(val, dict):
        for k in sorted(val.keys(), key=lambda x: (0, x) if isinstance(x, int) else (1, str(x))):
            raw.append(val[k])
    out: list[str] = []
    seen: set[str] = set()
    for item in raw:
        if isinstance(item, str) and item and item not in seen:
            seen.add(item)
            out.append(item)
    return out


def _as_dict_by_int(val: Any, id_field: str | None = None) -> dict[int, dict[str, Any]]:
    """Normalize a Lua integer-keyed table (which parses as list when 1..N or dict when sparse)."""
    out: dict[int, dict[str, Any]] = {}
    if isinstance(val, dict):
        for k_raw, item in val.items():
            if not isinstance(item, dict):
                continue
            key_int: int | None = None
            if id_field and item.get(id_field) is not None:
                try:
                    key_int = int(item[id_field])
                except (ValueError, TypeError):
                    key_int = None
            if key_int is None:
                try:
                    key_int = int(k_raw)
                except (ValueError, TypeError):
                    continue
            out[key_int] = item
    elif isinstance(val, list):
        for idx, item in enumerate(val, start=1):
            if not isinstance(item, dict):
                continue
            key_int = idx
            if id_field and item.get(id_field) is not None:
                try:
                    key_int = int(item[id_field])
                except (ValueError, TypeError):
                    key_int = idx
            out[key_int] = item
    return out


def _merge_prefer_richer(older: dict[str, Any], newer: dict[str, Any]) -> dict[str, Any]:
    """Merge two records for the same event, keeping all keys and preferring populated/newer fields."""
    merged = copy.deepcopy(older)
    for k, v in newer.items():
        if v is None:
            continue
        if k not in merged or merged[k] is None:
            merged[k] = copy.deepcopy(v)
        elif isinstance(merged[k], dict) and isinstance(v, dict):
            merged[k] = _merge_prefer_richer(merged[k], v)
        elif _is_empty_value(merged[k]) and not _is_empty_value(v):
            merged[k] = copy.deepcopy(v)
        elif merged[k] == 0 and isinstance(v, (int, float)) and not isinstance(v, bool) and v != 0:
            merged[k] = v
    return merged


def _deep_merge_unknown(older: Any, newer: Any) -> Any:
    """Forward-compatible fallback merger for unknown future fields (oldest -> newest)."""
    if newer is None:
        return copy.deepcopy(older)
    if older is None:
        return copy.deepcopy(newer)
    if isinstance(older, dict) and isinstance(newer, dict):
        out = copy.deepcopy(older)
        for k, v in newer.items():
            if k in out:
                out[k] = _deep_merge_unknown(out[k], v)
            else:
                out[k] = copy.deepcopy(v)
        return out
    if _is_empty_value(newer) and not _is_empty_value(older):
        return copy.deepcopy(older)
    return copy.deepcopy(newer)


def _latest_db_timestamp(db: dict[str, Any]) -> int:
    ts = 0
    chars = db.get("characters")
    if isinstance(chars, dict):
        for cdata in chars.values():
            if isinstance(cdata, dict):
                ts = max(ts, latest_char_timestamp(cdata))
    for outfit in _as_list(db.get("savedOutfits")):
        ts = max(ts, int(outfit.get("updatedAt") or outfit.get("createdAt") or 0))
    audit = db.get("auditReport")
    if isinstance(audit, dict):
        ts = max(ts, int(audit.get("auditedAt") or 0))
    ah = db.get("accountHeritage")
    if isinstance(ah, dict):
        ts = max(ts, int(ah.get("updatedAt") or 0))
    return ts


def _merge_event_list(
    lists: list[list[dict[str, Any]]],
    key_fn,
    sort_key_fn,
    conflict_resolver=None,
    renumber_id: bool = True,
    preserve_repeats: bool = False,
) -> list[dict[str, Any]]:
    merged: dict[Any, dict[str, Any]] = {}
    for lst in lists:
        occurrences: Counter = Counter()
        for row in lst:
            k = key_fn(row)
            if preserve_repeats:
                occurrences[k] += 1
                k = (k, occurrences[k])
            if k not in merged:
                merged[k] = copy.deepcopy(row)
            elif conflict_resolver is not None:
                merged[k] = conflict_resolver(merged[k], row)
            else:
                merged[k] = _merge_prefer_richer(merged[k], row)
    result = sorted(merged.values(), key=sort_key_fn)
    if renumber_id:
        for idx, row in enumerate(result, start=1):
            if "id" in row:
                row["id"] = idx
    return result


def _death_key(raw: dict[str, Any]) -> tuple:
    row = extract_death_record_row(raw)
    key = (row["diedAt"], row["mapId"], row["level"])
    return key if row["diedAt"] else (*key, row["id"], row["killerName"])


def _resolve_death(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
    # Take attribution as one revision. Filling in absent fields individually
    # would restore a cleared name, obsolete rivalKey, or old removal flag.
    if death_revision(extract_death_record_row(a)) > death_revision(extract_death_record_row(b)):
        a, b = b, a
    compact = "t" in b and "diedAt" not in b
    extras = {}
    for long, short in (("zone", "z"), ("subzone", "sz"), ("killingSpell", "sp"),
                        ("damageAmount", "dm"), ("inInstance", "i"), ("x", "x"), ("y", "y")):
        value = a.get(long, a.get(short))
        if value is not None:
            extras[short if compact else long] = value
    return _merge_prefer_richer(b, extras)


def _merge_party_runs(existing_runs: Any, incoming_runs: Any) -> list[dict[str, Any]]:
    merged: dict[tuple[str, int], dict[str, Any]] = {}
    for raw_list in (existing_runs, incoming_runs):
        for run in _as_list(raw_list):
            key = (str(run.get("dungeon") or ""), int(run.get("at") or 0))
            cur = merged.get(key)
            if not cur:
                rec = copy.deepcopy(run)
                if "bossNames" in rec:
                    rec["bossNames"] = _as_str_list(rec.get("bossNames"))[:8]
                merged[key] = rec
            else:
                base = _merge_prefer_richer(cur, run)
                base["seconds"] = max(int(cur.get("seconds") or 0), int(run.get("seconds") or 0))
                base["bosses"] = max(int(cur.get("bosses") or 0), int(run.get("bosses") or 0))
                base["myLevel"] = max(int(cur.get("myLevel") or 0), int(run.get("myLevel") or 0))
                bnames = _as_str_list(cur.get("bossNames"))
                for bn in _as_str_list(run.get("bossNames")):
                    if bn not in bnames:
                        bnames.append(bn)
                if bnames or "bossNames" in cur or "bossNames" in run:
                    base["bossNames"] = bnames[:8]
                merged[key] = base
    ordered_runs = sorted(merged.values(), key=lambda r: (int(r.get("at") or 0), str(r.get("dungeon") or "")))
    if len(ordered_runs) > 25:
        ordered_runs = ordered_runs[-25:]
    return ordered_runs


def _merge_gear_catalog(ordered: list[dict[str, Any]]) -> dict[int, dict[str, Any]]:
    catalog: dict[int, dict[str, Any]] = {}
    compact: dict[int, bool] = {}
    for bundle in ordered:
        for key, raw in _as_dict_by_int(bundle.get("gearCatalog")).items():
            rec = {_GEAR_LONG.get(k, k): v for k, v in raw.items()}
            if int(rec.get("firstSeenAt") or 0) > MAX_UNIX_SECONDS:
                rec.pop("firstSeenAt")
            iid = int(rec.get("itemId") or key)
            if iid <= 0:
                continue
            compact[iid] = "n" in raw and "name" not in raw
            cur = catalog.get(iid)
            if cur is None:
                catalog[iid] = copy.deepcopy(rec)
                continue
            a, b = (extract_gear_catalog_entry(r, iid) for r in (cur, rec))
            latest, earlier = (rec, cur) if b["lastSeenAt"] >= a["lastSeenAt"] else (cur, rec)
            merged = _merge_prefer_richer(latest, earlier)
            if latest.get("quality") is not None:  # 0 is a real quality, not a cache miss.
                merged["quality"] = latest["quality"]
            for field in ("equippedSec", "killsWith", "itemLevel", "lastSeenAt", "maxLevel"):
                if max(a[field], b[field]) > 0:
                    merged[field] = max(a[field], b[field])
            # fl is the acquisition level; mn is the first observed worn level.
            # An omitted mn in a compact row means the same value as fl.
            for field in ("firstLevel", "minLevel", "firstSeenAt"):
                positive = [val for val in (a[field], b[field]) if val > 0]
                if positive:
                    merged[field] = min(positive)
            first = min((a, b), key=lambda r: r["firstSeenAt"] or math.inf)
            if first["firstZone"]:
                merged["firstZone"] = first["firstZone"]
            origin = max((a, b), key=lambda r: _ORIGIN_PRIORITY.get(r["originType"], 0))
            if origin["originType"]:
                merged["originType"] = origin["originType"]
                if origin["originZone"]:
                    merged["originZone"] = origin["originZone"]
            catalog[iid] = merged

    for iid, rec in catalog.items():
        if compact[iid]:
            if rec.get("minLevel") == rec.get("firstLevel"):
                rec.pop("minLevel", None)
            catalog[iid] = {_GEAR_SHORT.get(k, k): v for k, v in rec.items()}
    return catalog


def _resolve_level(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
    # A longer duration is not evidence of a different level-up time. The
    # earliest positive observation anchors the boundary used by gear history.
    at, bt = int(a.get("reachedAt") or 0), int(b.get("reachedAt") or 0)
    if at and (not bt or at < bt):
        return _merge_prefer_richer(a, b)
    return _merge_prefer_richer(b, a)


def _normalize_snapshot_entry(snap: dict[str, Any], lv: int) -> dict[str, Any]:
    """Recount the actual sparse paperdoll. A saved counter is not evidence of equipment."""
    out = copy.deepcopy(snap)
    out["level"] = lv
    slots = {}
    quality_counts: Counter[int] = Counter()
    levels = []
    for sid, item in sorted(_as_dict_by_int(out.get("slots"), "slotId").items()):
        if not 1 <= sid <= 19 or not (int(item.get("itemId") or 0) > 0 or item.get("link")):
            continue
        item["slotId"] = sid
        slots[sid] = item
        quality = item.get("quality")
        if type(quality) is int and quality >= 0:
            quality_counts[min(5, quality)] += 1
        ilvl = int(item.get("ilvl") or item.get("itemLevel") or 0)
        if sid not in (4, 19) and ilvl > 0:
            levels.append(ilvl)
    # WoW can serialize a paperdoll as an array with explicit nil placeholders
    # between occupied slots. Only non-nil entries count as reported items.
    raw_slots = out.get("slots") or {}
    values = raw_slots.values() if isinstance(raw_slots, dict) else raw_slots
    if out.get("complete") is True and (
        not slots or int(out.get("slotCount", len(slots))) != len(slots)
        or sum(value is not None for value in values) != len(slots)
    ):
        # A truncated payload is not confirmation that a slot was emptied.
        out.pop("complete")
    out["slots"] = slots
    out["slotCount"] = len(slots)
    out["qualityCounts"] = dict(quality_counts)
    out["ilvlCount"] = len(levels)
    out["avgIlvl"] = math.floor(sum(levels) * 10 / len(levels) + 0.5) / 10 if levels else 0
    return out


def _choose_snapshot(candidates: list[dict[str, Any]]) -> dict[str, Any]:
    # Compare whole captures, never import another moment's slots, money or zone.
    # Old clients could observe just one loaded item during logout. Only a later
    # verified scan can prove that fewer equipped slots represent a real change.
    if len(candidates) == 1:
        return candidates[0]

    def source_rank(snap: dict[str, Any]) -> tuple:
        return bool(snap["slots"]), snap.get("source") != "backfill"

    best_source = max(map(source_rank, candidates))
    candidates = [s for s in candidates if source_rank(s) == best_source]
    latest_complete = max(
        (int(s.get("ts") or 0) for s in candidates if s.get("source") == "live" and s.get("complete") is True),
        default=0,
    )
    return max(
        (s for s in candidates if not latest_complete or int(s.get("ts") or 0) >= latest_complete),
        key=lambda s: (s["slotCount"], int(s.get("ts") or 0) > 0,
                       s.get("complete") is True, s.get("source") == "live",
                       int(s.get("ts") or 0), sum(s["qualityCounts"].values()),
                       s["ilvlCount"], serialize_lua_value(s)),
    )


def _merge_level_snapshots(ordered: list[dict[str, Any]]) -> dict[int, dict[str, Any]]:
    levels: dict[int, list[dict[str, Any]]] = defaultdict(list)
    for b in ordered:
        snaps = b.get("levelSnapshots")
        # A Lua table containing only [1], or a contiguous range, is a Python
        # list. Honor each explicit level before the table position.
        for key, snap in _as_dict_by_int(snaps).items():
            lv = int(snap.get("level", key) or 0)
            if 0 < lv <= 255:
                levels[lv].append(_normalize_snapshot_entry(snap, lv))
    return {lv: _choose_snapshot(levels[lv]) for lv in sorted(levels)}


def _merge_char_sheet(ordered: list[dict[str, Any]]) -> dict[str, Any]:
    best: dict[str, Any] = {}
    best_key = (-1, -1)
    for b in ordered:
        cs = b.get("charSheet")
        if not isinstance(cs, dict) or not cs:
            continue
        upd = int(cs.get("updatedAt") or 0)
        eq_len = len(_as_list(cs.get("equipment")))
        rank = (1 if eq_len > 0 else 0, upd)
        if not best:
            best = copy.deepcopy(cs)
            best_key = rank
        elif rank >= best_key:
            merged = copy.deepcopy(cs)
            # Backfill bags / lockouts / unknown keys if newer sheet omitted them
            for k, v in best.items():
                if k not in merged or _is_empty_value(merged[k]):
                    merged[k] = copy.deepcopy(v)
            best = merged
            best_key = rank
        else:
            for k, v in cs.items():
                if k not in best or _is_empty_value(best[k]):
                    best[k] = copy.deepcopy(v)
    return best


def _gold_row_style(row: dict[str, Any]) -> str:
    if ("t" in row or "d" in row or "c" in row) and "recordedAt" not in row and "deltaCopper" not in row:
        return "short"
    if ("ts" in row or "delta" in row) and "recordedAt" not in row and "deltaCopper" not in row:
        return "v8_long"
    return "legacy"


def _gold_key(row: dict[str, Any]) -> tuple[int, str, int]:
    entry = extract_gold_row(row)
    return entry["recordedAt"], entry["category"], entry["deltaCopper"]


def _reconcile_bursts(streams: list[list[dict]]) -> bool:
    """Prefer the detailed history when a second device saved a combined receipt.

    Older clients grouped even non-adjacent small receipts of the same kind.
    Require an exact total, endpoint and continuous balances across any
    intervening transactions. Preserve all rows if this can't be verified.
    """
    if len(streams) < 2:
        return False
    possible = defaultdict(list)
    events = []
    for i, rows in enumerate(streams):
        ledger = []
        for j, raw in enumerate(rows):
            row = extract_gold_row(raw)
            ts, delta, cat = row["recordedAt"], row["deltaCopper"], row["category"]
            key = (cat, row["level"], row["zone"])
            eligible = ts > 0 and delta > 0 and cat in ("loot", "other") and not (raw.get("qid") or raw.get("questId"))
            balance = gold.ledger_balance(raw)
            if eligible:
                possible[ts, key].append((i, j, delta, balance, row["mapId"]))
            ledger.append((ts, key, delta, balance, row["mapId"], eligible and delta < 10000))
        events.append(ledger)

    uncertain = False
    covered = [set() for _ in streams]
    for i, ledger in enumerate(events):
        for j, (ts, key, delta, balance, map_id, small) in enumerate(ledger):
            if not small:
                continue
            for other, index, total, end_balance, other_map in possible[ts, key]:
                if i == other or total <= delta or (map_id and other_map and map_id != other_map):
                    continue
                if balance is None or balance != end_balance:
                    uncertain = True
                    continue
                amount = delta
                for k in range(j - 1, -1, -1):
                    prior_ts, prior_key, prior, prior_balance, prior_map, tiny = ledger[k]
                    if ts - prior_ts > 86400 or prior_balance is None or prior_balance + ledger[k + 1][2] != ledger[k + 1][3]:
                        break
                    if tiny and prior_key == key and prior_map == map_id:
                        amount += prior
                        if amount >= total:
                            break
                if amount == total:
                    covered[other].add(index)
                else:
                    uncertain = True
    for i, rows in enumerate(streams):
        streams[i] = [row for j, row in enumerate(rows) if j not in covered[i]]
    return uncertain


def _rollup_cutoff(roll: dict) -> int:
    return int(roll.get("cutoffTs") or roll.get("beforeTs") or roll.get("lastTs") or 0)


def _unrolled_ledgers(
    ordered: list[dict[str, Any]],
) -> tuple[list[list[dict]], bool, Callable[[dict], tuple]]:
    """Use archived amount changes, not timestamp proximity, to prove overlap."""
    streams = [gold_history(b) for b in ordered]
    uncertain = _reconcile_bursts(streams)
    # Two payments can share time, category and amount. Only split the key
    # when distinct balances prove it, so older rows without a balance can
    # still match a unique newer observation.
    endings = defaultdict(set)
    for stream in streams:
        for row in stream:
            endings[_gold_key(row)].add(gold.ledger_balance(row))
    split = {k for k, balances in endings.items() if len(balances - {None}) > 1}
    uncertain |= any(None in endings[k] for k in split)

    def identity(row: dict) -> tuple:
        key = _gold_key(row)
        return (*key, gold.ledger_balance(row)) if key in split else key

    totals = [gold.rollup(b) for b in ordered]
    cutoffs = [_rollup_cutoff(roll) for roll in totals]
    counts = [gold.rollup_count(r) for r in totals]
    latest = max(range(len(ordered)), key=lambda i: (cutoffs[i], counts[i], i))
    current = extract_rolled_up_gold_categories(totals[latest])
    if not current:
        return streams, uncertain, identity
    retained = Counter(identity(row) for row in streams[latest])
    cutoff = cutoffs[latest]
    # Old archives had no cutoff. The first retained row bounds a possible
    # prefix but cannot by itself establish that any transaction was archived.
    end = cutoff or min((key[0] for key in retained if key[0] > 0), default=0)
    for i, stream in enumerate(streams):
        if i == latest:
            continue
        before = extract_rolled_up_gold_categories(totals[i])
        keep = retained.copy()
        groups: dict[tuple[str, int], list[int]] = defaultdict(list)
        amounts: Counter = Counter()
        neutral = []
        for j in reversed(range(len(stream))):
            key = identity(stream[j])
            ts, cat, delta = key[:3]
            if ts <= 0 or (end and ts > end):
                continue
            if keep[key]:
                keep[key] -= 1
                continue
            if delta == 0:
                neutral.append(j)
                continue
            bucket = ("rollup" if current.keys() == {"rollup"} else cat, int(delta < 0))
            groups[bucket].append(j)
            amounts[bucket] += abs(delta)
        covered = set()
        count_matches = counts[latest] - counts[i] == sum(map(len, groups.values())) + len(neutral)
        for (cat, direction), indices in groups.items():
            change = current.get(cat, (0, 0))[direction] - before.get(cat, (0, 0))[direction]
            if change == amounts[cat, direction] and (cutoff or count_matches):
                covered.update(indices)
            elif change > 0:
                uncertain = True
        if count_matches and len(covered) + len(neutral) == counts[latest] - counts[i]:
            covered.update(neutral)
        streams[i] = [row for j, row in enumerate(stream) if j not in covered]
    return streams, uncertain, identity


def _resolve_gold_row_conflict(older: dict[str, Any], newer: dict[str, Any]) -> dict[str, Any]:
    """Merge duplicate goldLedger rows seamlessly even across Schema <=7 long & Schema v8 short keys."""
    old_style = _gold_row_style(older)
    new_style = _gold_row_style(newer)
    if old_style == new_style:
        out = _merge_prefer_richer(older, newer)
        for k in ("balanceCopper", "b", "balance"):
            if newer.get(k) is not None:
                out[k] = newer[k]  # A confirmed zero is meaningful.
        return out

    out = copy.deepcopy(newer)
    old_f, new_f = extract_gold_row(older), extract_gold_row(newer)
    for key, short in (("zone", "z"), ("level", "l"), ("mapId", "m")):
        if not new_f[key] and old_f[key]:
            out[short if new_style == "short" else key] = old_f[key]
    if gold.ledger_balance(newer) is None and gold.ledger_balance(older) is not None:
        key = {"short": "b", "v8_long": "balance", "legacy": "balanceCopper"}[new_style]
        out[key] = old_f["balanceCopper"]
    # Carry over extra rich quest/item annotation fields (questId, questTitle, xpReward, etc.)
    _std_gold_keys = {
        "id", "recordedAt", "ts", "t", "deltaCopper", "delta", "d",
        "balanceCopper", "balance", "b", "category", "c", "zone", "z", "level", "l", "mapId", "m",
    }
    for k, v in older.items():
        if k not in _std_gold_keys and k not in out and not _is_empty_value(v):
            out[k] = copy.deepcopy(v)
    return out


def _merge_legacy_entry(cur: dict[str, Any], lc: dict[str, Any]) -> dict[str, Any]:
    """Monotonic CRDT merge for one legacy/heritage/explore achievement entry."""
    merged_lc = _merge_prefer_richer(cur, lc)
    for meta_k in ("isZoneExplore", "isLegacyPoint", "points", "zoneKey", "catName", "catId", "isExplore"):
        if meta_k in lc and lc[meta_k] is not None:
            if meta_k == "points":
                merged_lc[meta_k] = max(int(cur.get(meta_k) or 0), int(lc.get(meta_k) or 0))
            elif isinstance(lc[meta_k], bool):
                merged_lc[meta_k] = bool(cur.get(meta_k)) or bool(lc[meta_k])
            elif lc[meta_k] != "":
                merged_lc[meta_k] = lc[meta_k]

    done = bool(cur.get("completed")) or bool(lc.get("completed"))
    cur_v = max(int(cur.get("cur") or 0), int(lc.get("cur") or 0))
    max_v = max(int(cur.get("max") or 1), int(lc.get("max") or 1))
    merged_lc["completed"] = done
    merged_lc["cur"] = max_v if done else cur_v
    merged_lc["max"] = max_v
    if "pct" in cur or "pct" in lc:
        merged_lc["pct"] = 100 if done else max(int(cur.get("pct") or 0), int(lc.get("pct") or 0))
    if done:
        if "missing" in merged_lc or "missing" in cur or "missing" in lc:
            merged_lc["missing"] = []
    elif int(lc.get("cur") or 0) >= int(cur.get("cur") or 0) and lc.get("missing") is not None:
        merged_lc["missing"] = _as_str_list(lc.get("missing"))
    elif "missing" in merged_lc:
        merged_lc["missing"] = _as_str_list(merged_lc.get("missing"))
    if "doneNames" in cur or "doneNames" in lc:
        done_names = _as_str_list(cur.get("doneNames"))
        for dn in _as_str_list(lc.get("doneNames")):
            if dn not in done_names:
                done_names.append(dn)
        merged_lc["doneNames"] = done_names
    if lc.get("earnedDate"):
        merged_lc["earnedDate"] = lc["earnedDate"]
    return merged_lc


def _merge_gold_bucket(cur: Any, inc: Any) -> Any:
    """Monotonic CRDT merge for a rolledUpGold category/level bucket."""
    if isinstance(cur, dict) and isinstance(inc, dict):
        out = copy.deepcopy(cur)
        for k, v in inc.items():
            if v is None:
                continue
            if k in ("inc", "income", "in", "incomeCopper", "exp", "expense", "out", "expenseCopper", "count", "cnt", "peakBalance"):
                out[k] = max(abs(int(out.get(k) or 0)), abs(int(v or 0)))
            elif k == "net" and isinstance(v, (int, float)) and not isinstance(v, bool):
                prev_n = int(out.get(k) or 0)
                out[k] = int(v) if abs(int(v)) >= abs(prev_n) else prev_n
            elif isinstance(out.get(k), dict) and isinstance(v, dict):
                out[k] = _merge_gold_bucket(out[k], v)
            elif k not in out or _is_empty_value(out[k]):
                out[k] = copy.deepcopy(v)
        # Keep net consistent if income & expense are both tracked
        inc_k = next((cand for cand in ("inc", "income", "in") if cand in out), None)
        exp_k = next((cand for cand in ("exp", "expense", "out") if cand in out), None)
        if "net" in out and inc_k and exp_k:
            out["net"] = int(out[inc_k] or 0) - abs(int(out[exp_k] or 0))
        return out
    if isinstance(cur, (int, float)) and isinstance(inc, (int, float)) and not isinstance(cur, bool) and not isinstance(inc, bool):
        return inc if abs(inc) >= abs(cur) else cur
    return copy.deepcopy(inc if not _is_empty_value(inc) else cur)


def _merge_rolled_up_gold(values: list[Any]) -> dict[str, Any]:
    """Losslessly merge Schema v8 rolledUpGold structures across devices (monotonic CRDT)."""
    merged: dict[str, Any] = {}

    def _top_amt(r: dict[str, Any]) -> int:
        return abs(int(r.get("a") or r.get("amount") or extract_gold_row(r)["deltaCopper"] or 0))

    top_exp_lists: list[list[dict[str, Any]]] = []
    top_inc_lists: list[list[dict[str, Any]]] = []
    values = [v for v in values if isinstance(v, dict) and v]
    values.sort(key=lambda v: (_rollup_cutoff(v), gold.rollup_count(v)))
    mixed_categories = any(v.get("byCat") for v in values) and any(v.get("byCategory") for v in values)
    for raw in values:
        if mixed_categories and raw.get("byCategory") and not raw.get("byCat"):
            modern = {}
            for cat, (income, expense) in extract_rolled_up_gold_categories(raw).items():
                bucket = raw["byCategory"].get(cat)
                modern[cat] = {"inc": income, "exp": expense, "net": income - expense}
                if isinstance(bucket, dict) and bucket.get("count") is not None:
                    modern[cat]["cnt"] = bucket["count"]
            raw = {**raw, "byCat": modern}
        for k, v in raw.items():
            if v is None:
                continue
            if k == "unverified":
                merged[k] = bool(merged.get(k)) or bool(v)
            elif k == "topIncome" and isinstance(v, dict):
                # The biggest single deposit and its metadata are one record.
                # It is neither an additional transaction nor a cash balance.
                old = merged.get(k) or {}
                amount = _top_amt(v)
                previous = _top_amt(old)
                if amount and (amount > previous or (
                    amount == previous and (extract_gold_row(v)["recordedAt"] or math.inf) < (extract_gold_row(old)["recordedAt"] or math.inf)
                )):
                    merged[k] = copy.deepcopy(v)
            elif k in ("topExpenses", "topIncomes"):
                lst = _as_list(v)
                if k == "topExpenses":
                    top_exp_lists.append(lst)
                else:
                    top_inc_lists.append(lst)
            elif k in ("oldestTs", "firstTs"):
                vals = [int(x) for x in (merged.get(k), v) if isinstance(x, (int, float)) and int(x) > 0]
                if vals:
                    merged[k] = min(vals)
            elif k in (
                "count",
                "rowsRolled",
                "totalIn",
                "totalOut",
                "maxSingleExpense",
                "totalIncome",
                "totalExpense",
                "income",
                "expense",
                "cutoffTs",
                "beforeTs",
                "updatedAt",
                "lastRolledAt",
                "lastTs",
                "version",
            ):
                if isinstance(v, (int, float)) and not isinstance(v, bool):
                    if k in ("expense", "totalExpense", "totalOut"):
                        v = abs(v)
                    merged[k] = max(int(merged.get(k) or 0), int(v))
                else:
                    merged[k] = copy.deepcopy(v)
            elif k in ("byCat", "byCategory", "categories", "buckets", "byLevel", "levels", "dayNet") and isinstance(v, (dict, list)):
                dest = merged.setdefault(k, {})
                for bk, bv in (v.items() if isinstance(v, dict) else enumerate(v, 1)):
                    if k == "byLevel" and str(bk).isdigit():
                        bk = int(bk)
                    if k in ("dayNet", "byLevel") and type(bv) in (int, float):
                        # A later sale or purchase may lower either value to zero.
                        dest[bk] = bv
                    elif bk in dest:
                        dest[bk] = _merge_gold_bucket(dest[bk], bv)
                    else:
                        dest[bk] = copy.deepcopy(bv)
            elif k in merged:
                merged[k] = _merge_gold_bucket(merged[k], v)
            else:
                merged[k] = copy.deepcopy(v)

    if top_exp_lists:
        deduped = _merge_event_list(
            top_exp_lists,
            key_fn=lambda r: (
                extract_gold_row(r)["recordedAt"],
                extract_gold_row(r)["category"],
                _top_amt(r),
            ),
            sort_key_fn=lambda r: (-_top_amt(r), extract_gold_row(r)["recordedAt"]),
            conflict_resolver=_resolve_gold_row_conflict,
            renumber_id=False,
        )
        merged["topExpenses"] = deduped[:15]
    if top_inc_lists:
        deduped_in = _merge_event_list(
            top_inc_lists,
            key_fn=lambda r: (
                extract_gold_row(r)["recordedAt"],
                extract_gold_row(r)["category"],
                _top_amt(r),
            ),
            sort_key_fn=lambda r: (-_top_amt(r), extract_gold_row(r)["recordedAt"]),
            conflict_resolver=_resolve_gold_row_conflict,
            renumber_id=False,
        )
        merged["topIncomes"] = deduped_in[:15]
    # Disjoint categories can make the reconciled total larger than every
    # individual snapshot. Preserve any additional, uncategorized legacy sum.
    buckets = merged.get("byCat") or merged.get("byCategory")
    if isinstance(buckets, dict) and buckets:
        categories = extract_rolled_up_gold_categories(merged)
        for i, (field, alias) in enumerate((("totalIn", "totalIncome"), ("totalOut", "totalExpense"))):
            amount = sum(pair[i] for pair in categories.values())
            prior = max(int(merged.get(field) or 0), int(merged.get(alias) or 0))
            if prior > amount:
                merged["unverified"] = True
            if amount or prior or field in merged:
                merged[field] = max(amount, prior)
                if alias in merged:
                    merged[alias] = merged[field]
        count = sum(int(r.get("cnt") or r.get("count") or 0)
                    for r in buckets.values() if isinstance(r, dict))
        if count:
            merged["count"] = max(count, int(merged.get("count") or 0))
    return merged


def _merge_zone_time_totals(values: list[Any]) -> dict[Any, Any]:
    """Monotonic CRDT merge for Schema v8 zoneTimeTotals maps (compact {m,z,s,v,lo,hi,a,b} or scalar)."""
    merged: dict[Any, Any] = {}
    for raw in values:
        if not isinstance(raw, dict) or not raw:
            continue
        for k, v in raw.items():
            if v is None:
                continue
            cur = merged.get(k)
            if cur is None:
                merged[k] = copy.deepcopy(v)
            elif isinstance(cur, (int, float)) and isinstance(v, (int, float)) and not isinstance(cur, bool) and not isinstance(v, bool):
                merged[k] = max(int(cur), int(v))
            elif isinstance(cur, dict) and isinstance(v, dict):
                out = _merge_prefer_richer(cur, v)
                for max_k in ("s", "seconds", "sec", "activeSeconds", "activeSec", "totalSec", "v", "visits", "count", "hi", "maxLv", "maxLevel", "b", "lastAt"):
                    if max_k in cur or max_k in v:
                        out[max_k] = max(int(cur.get(max_k) or 0), int(v.get(max_k) or 0))
                for min_k in ("lo", "minLv", "minLevel", "a", "firstAt"):
                    cands = [int(x.get(min_k) or 0) for x in (cur, v) if int(x.get(min_k) or 0) > 0]
                    if cands:
                        out[min_k] = min(cands)
                merged[k] = out
            else:
                merged[k] = copy.deepcopy(v)
    return merged


def _merge_compact_explore_val(cur: Any, inc: Any) -> Any:
    """Monotonic CRDT merge for compact exploreState[achId] values (true | int | 'cur:1,2,3' | dict)."""
    if cur is True or inc is True:
        return True
    if isinstance(cur, dict) and isinstance(inc, dict):
        return _merge_legacy_entry(cur, inc)
    if cur in (None, False, 0):
        return copy.deepcopy(inc)
    if inc in (None, False, 0):
        return copy.deepcopy(cur)

    def _parse_val(val: Any) -> tuple[int, list[str]]:
        if isinstance(val, int) and not isinstance(val, bool):
            return val, []
        if isinstance(val, str):
            if ":" in val:
                c_s, l_s = val.split(":", 1)
                c_i = int(c_s) if c_s.isdigit() else 0
                toks = [t.strip() for t in l_s.split(",") if t.strip()]
                return c_i, toks
            return (int(val) if val.isdigit() else 0), []
        return 0, []

    if isinstance(cur, (int, str)) and isinstance(inc, (int, str)):
        c1, t1 = _parse_val(cur)
        c2, t2 = _parse_val(inc)
        merged_toks: list[str] = list(t1)
        for tok in t2:
            if tok not in merged_toks:
                merged_toks.append(tok)
        best_c = max(c1, c2, len(merged_toks))
        if merged_toks:
            return f"{best_c}:{','.join(merged_toks)}"
        return best_c
    return copy.deepcopy(inc)


def _merge_explore_state(ordered: list[dict[str, Any]]) -> Any:
    """Monotonic CRDT merge for Schema v8 per-character exploreState."""
    newest_non_empty: Any = None
    for b in ordered:
        es = b.get("exploreState")
        if es is not None and not _is_empty_value(es):
            newest_non_empty = es
    if newest_non_empty is None:
        return None

    if isinstance(newest_non_empty, list):
        by_id: dict[int, dict[str, Any]] = {}
        for b in ordered:
            for item in extract_heritage_entries(b.get("exploreState"), default_is_explore=True):
                aid = int(item["id"])
                by_id[aid] = _merge_legacy_entry(by_id[aid], item) if aid in by_id else copy.deepcopy(item)
        return [by_id[k] for k in sorted(by_id.keys())]

    if isinstance(newest_non_empty, dict):
        merged_dict: dict[Any, Any] = {}
        for b in ordered:
            es = b.get("exploreState")
            if isinstance(es, dict):
                for k, v in es.items():
                    if v is None:
                        continue
                    cur = merged_dict.get(k)
                    if cur is None:
                        merged_dict[k] = copy.deepcopy(v)
                    else:
                        merged_dict[k] = _merge_compact_explore_val(cur, v)
        return merged_dict
    return copy.deepcopy(newest_non_empty)


def _pipe_union(a: Any, b: Any) -> str:
    parts: list[str] = []
    seen: set[str] = set()
    for val in (a, b):
        items = val if isinstance(val, list) else (val.split("|") if isinstance(val, str) and val else [])
        for item in items:
            if isinstance(item, str) and item and item not in seen:
                seen.add(item)
                parts.append(item)
    return "|".join(parts)


def _merge_compact_heritage_entry(cur: dict[str, Any], inc: dict[str, Any]) -> dict[str, Any]:
    """Monotonic CRDT merge for compact Schema v8 accountHeritage entry ({n,c,max,cur,done,ze,em,d,i,p,ed,cr,dn})."""
    out = copy.deepcopy(cur)
    for str_k in ("n", "d", "ed"):
        if inc.get(str_k) and (not out.get(str_k) or str_k == "ed"):
            out[str_k] = inc[str_k]
    for opt_k in ("c", "i"):
        if inc.get(opt_k) and not out.get(opt_k):
            out[opt_k] = inc[opt_k]
    for flag_k in ("ze", "em", "done"):
        if cur.get(flag_k) is True or inc.get(flag_k) is True:
            out[flag_k] = True
    if "max" in cur or "max" in inc:
        max_v = max(int(cur.get("max") or 1), int(inc.get("max") or 1))
        if max_v != 1 or "max" in cur or "max" in inc:
            out["max"] = max_v
    if "p" in cur or "p" in inc:
        pv = max(int(cur.get("p") or 0), int(inc.get("p") or 0))
        if pv > 0:
            out["p"] = pv
    if out.get("done") is True:
        out.pop("dn", None)
        if "cur" in cur or "cur" in inc:
            out["cur"] = max(int(out.get("max") or 1), int(cur.get("cur") or 0), int(inc.get("cur") or 0))
    else:
        if "cur" in cur or "cur" in inc:
            cv = max(int(cur.get("cur") or 0), int(inc.get("cur") or 0))
            if cv > 0:
                out["cur"] = cv
        if "dn" in cur or "dn" in inc:
            dn_u = _pipe_union(cur.get("dn"), inc.get("dn"))
            if dn_u:
                out["dn"] = dn_u
    if "cr" in cur or "cr" in inc:
        cr_u = _pipe_union(cur.get("cr"), inc.get("cr"))
        if cr_u:
            out["cr"] = cr_u
    return out


def _merge_account_heritage_and_cats(ordered_dbs: list[dict[str, Any]]) -> tuple[Any, list[str] | None]:
    """Losslessly merge Schema v8 accountHeritage + accountHeritageCats across devices (including v7 legacy fold)."""
    # 1. Build unified accountHeritageCats table (preserving newest DB's list order first)
    merged_cats: list[str] = []
    has_cats = False
    for db in reversed(ordered_dbs):
        raw_cats = db.get("accountHeritageCats")
        if isinstance(raw_cats, list) and raw_cats:
            has_cats = True
            for nm in raw_cats:
                if isinstance(nm, str) and nm and nm not in merged_cats:
                    merged_cats.append(nm)
    for db in ordered_dbs:
        raw_cats = db.get("accountHeritageCats")
        if isinstance(raw_cats, list) and raw_cats:
            has_cats = True
            for nm in raw_cats:
                if isinstance(nm, str) and nm and nm not in merged_cats:
                    merged_cats.append(nm)

    def _intern_cat(cat_name: str) -> int:
        if not cat_name:
            return 0
        if cat_name not in merged_cats:
            merged_cats.append(cat_name)
        return merged_cats.index(cat_name) + 1

    def _remap_cat_id(raw_c: Any, src_cats: Any) -> Any:
        if isinstance(raw_c, int) and raw_c > 0 and isinstance(src_cats, list) and raw_c <= len(src_cats):
            nm = src_cats[raw_c - 1]
            if isinstance(nm, str) and nm:
                return _intern_cat(nm)
        return raw_c

    newest_shape: Any = None
    wrapper_container_key: str | None = None
    wrapper_meta: dict[str, Any] = {}
    by_id: dict[int, dict[str, Any]] = {}
    str_key_mode = False
    compact_mode = False

    for db in ordered_dbs:
        ah = db.get("accountHeritage")
        if ah is None or _is_empty_value(ah):
            continue
        src_cats = db.get("accountHeritageCats")
        newest_shape = ah
        inner_items: Any = ah
        if isinstance(ah, dict):
            found_inner = False
            for ck in ("items", "entries", "points", "byId", "records", "snapshot", "achievements"):
                inner = ah.get(ck)
                if isinstance(inner, (list, dict)):
                    wrapper_container_key = ck
                    inner_items = inner
                    found_inner = True
                    if isinstance(inner, dict) and any(isinstance(k, str) for k in inner.keys()):
                        str_key_mode = True
                    for mk, mv in ah.items():
                        if mk == ck or mv is None:
                            continue
                        if mk == "updatedAt":
                            wrapper_meta[mk] = max(int(wrapper_meta.get(mk) or 0), int(mv or 0))
                        else:
                            wrapper_meta[mk] = copy.deepcopy(mv)
                    break
            if not found_inner and any(isinstance(k, str) for k in ah.keys()):
                str_key_mode = True

        # Detect whether this DB stores compact Schema v8 entries ({n, c, ...} without 'name')
        sample_dicts = list(inner_items.values()) if isinstance(inner_items, dict) else (inner_items if isinstance(inner_items, list) else [])
        is_db_compact = any(isinstance(x, dict) and "n" in x and "name" not in x for x in sample_dicts)
        if is_db_compact:
            compact_mode = True

        if is_db_compact and isinstance(inner_items, dict):
            for k_raw, raw_entry in inner_items.items():
                if not isinstance(raw_entry, dict):
                    continue
                try:
                    aid = int(raw_entry.get("id") or k_raw)
                except (ValueError, TypeError):
                    continue
                if aid <= 0:
                    continue
                remapped = copy.deepcopy(raw_entry)
                if "c" in remapped and has_cats:
                    remapped["c"] = _remap_cat_id(remapped["c"], src_cats)
                by_id[aid] = _merge_compact_heritage_entry(by_id[aid], remapped) if aid in by_id else remapped
        else:
            for entry in extract_heritage_entries(ah, default_is_explore=False, account_heritage_cats=src_cats):
                aid = int(entry["id"])
                by_id[aid] = _merge_legacy_entry(by_id[aid], entry) if aid in by_id else copy.deepcopy(entry)

    if newest_shape is None:
        return None, (merged_cats if has_cats else None)

    # Cross-version v7 <-> v8 safeguard: fold higher-progress account-wide legacy points from any v7 character snapshots
    for db in ordered_dbs:
        chars = db.get("characters")
        if not isinstance(chars, dict):
            continue
        for cdata in chars.values():
            if not isinstance(cdata, dict):
                continue
            for entry in extract_heritage_entries(cdata.get("legacySnapshot"), default_is_explore=False):
                aid = int(entry["id"])
                is_point = bool(entry.get("isLegacyPoint")) and not bool(entry.get("isZoneExplore"))
                if aid not in by_id and not is_point:
                    continue
                if compact_mode:
                    compact_inc: dict[str, Any] = {}
                    if entry.get("name"):
                        compact_inc["n"] = entry["name"]
                    if entry.get("catName") and has_cats:
                        compact_inc["c"] = _intern_cat(str(entry["catName"]))
                    if int(entry.get("max") or 1) != 1:
                        compact_inc["max"] = int(entry["max"])
                    if entry.get("isZoneExplore"):
                        compact_inc["ze"] = True
                    elif entry.get("isExploreMeta"):
                        compact_inc["em"] = True
                    else:
                        if entry.get("completed"):
                            compact_inc["done"] = True
                        if int(entry.get("cur") or 0) > 0:
                            compact_inc["cur"] = int(entry["cur"])
                        if entry.get("earnedDate"):
                            compact_inc["ed"] = entry["earnedDate"]
                    if int(entry.get("points") or 0) > 0:
                        compact_inc["p"] = int(entry["points"])
                    if entry.get("criteria"):
                        compact_inc["cr"] = "|".join(entry["criteria"])
                    by_id[aid] = _merge_compact_heritage_entry(by_id[aid], compact_inc) if aid in by_id else compact_inc
                else:
                    by_id[aid] = _merge_legacy_entry(by_id[aid], entry) if aid in by_id else copy.deepcopy(entry)

    # Reconstruct in the newest DB's container format
    if wrapper_container_key is not None and isinstance(newest_shape, dict):
        inner_template = newest_shape.get(wrapper_container_key)
        if isinstance(inner_template, list):
            inner_out: Any = [by_id[k] for k in sorted(by_id.keys())]
        else:
            inner_out = {(str(k) if str_key_mode else k): by_id[k] for k in sorted(by_id.keys())}
        return {**wrapper_meta, wrapper_container_key: inner_out}, (merged_cats if has_cats else None)

    if isinstance(newest_shape, list):
        return [by_id[k] for k in sorted(by_id.keys())], (merged_cats if has_cats else None)

    return {(str(k) if str_key_mode else k): by_id[k] for k in sorted(by_id.keys())}, (merged_cats if has_cats else None)


def _merge_saved_outfits(ordered_dbs: list[dict[str, Any]]) -> list[dict[str, Any]]:
    by_key: dict[str, dict[str, Any]] = {}
    for db in ordered_dbs:
        for raw_outfit in _as_list(db.get("savedOutfits")):
            oid = str(raw_outfit.get("id") or "").strip()
            if not oid:
                oid = f"anon|{raw_outfit.get('name', '')}|{int(raw_outfit.get('createdAt') or 0)}"
            outfit = copy.deepcopy(raw_outfit)
            slots_map = _as_dict_by_int(outfit.get("slots"), "slotId")
            norm_slots: dict[int, dict[str, Any]] = {}
            for sid, srec in sorted(slots_map.items()):
                sc = copy.deepcopy(srec)
                sc["slotId"] = sid
                norm_slots[sid] = sc
            outfit["slots"] = norm_slots

            cur = by_key.get(oid)
            if not cur:
                by_key[oid] = outfit
            else:
                cur_upd = int(cur.get("updatedAt") or cur.get("createdAt") or 0)
                new_upd = int(outfit.get("updatedAt") or outfit.get("createdAt") or 0)
                if (new_upd, len(norm_slots)) >= (cur_upd, len(cur.get("slots") or {})):
                    winner, loser = outfit, cur
                else:
                    winner, loser = cur, outfit
                c_times = [
                    int(x.get("createdAt") or 0)
                    for x in (winner, loser)
                    if int(x.get("createdAt") or 0) > 0
                ]
                if c_times:
                    winner["createdAt"] = min(c_times)
                if not winner.get("classToken") and loser.get("classToken"):
                    winner["classToken"] = loser["classToken"]
                by_key[oid] = winner

    return sorted(
        by_key.values(),
        key=lambda o: (-int(o.get("updatedAt") or o.get("createdAt") or 0), str(o.get("id") or "")),
    )


def _merge_pvp_data(ordered: list[dict[str, Any]]) -> dict[str, Any] | None:
    """Lossless CRDT merge for v1.6+ 3-pillar pvpData (kills, matches, duels, streaks)."""
    raws = [b.get("pvpData") for b in ordered if isinstance(b.get("pvpData"), dict)]
    if not raws:
        return None

    def _resolve_kill(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
        out = _merge_prefer_richer(a, b)
        out["honor"] = max(int(a.get("honor") or 0), int(b.get("honor") or 0))
        out["victimLevel"] = max(int(a.get("victimLevel") or 0), int(b.get("victimLevel") or 0))
        if b.get("source") == "chat" or a.get("source") == "chat":
            out["source"] = "chat"
        return out

    kills = _merge_event_list(
        [_as_list(p.get("kills")) for p in raws],
        key_fn=lambda r: (
            int(r.get("ts") or 0),
            bool(r.get("isBg")),
            str(r.get("victimName") or "").lower(),
            str(r.get("zone") or ""),
        ),
        sort_key_fn=lambda r: (int(r.get("ts") or 0), str(r.get("victimName") or "")),
        conflict_resolver=_resolve_kill,
    )[-500:]

    matches = _merge_event_list(
        [_as_list(p.get("matches")) for p in raws],
        key_fn=lambda r: (
            int(r.get("ts") or 0),
            str(r.get("bgKey") or ""),
            str(r.get("name") or ""),
            int(r.get("elapsedSec") or 0),
        ),
        sort_key_fn=lambda r: int(r.get("ts") or 0),
    )[-300:]

    duels = _merge_event_list(
        [_as_list(p.get("duels")) for p in raws],
        key_fn=lambda r: (
            int(r.get("ts") or 0),
            str(r.get("opponent") or "").lower(),
            bool(r.get("won")),
        ),
        sort_key_fn=lambda r: int(r.get("ts") or 0),
    )[-300:]

    duel_best = max(int(p.get("duelBestStreak") or 0) for p in raws)
    duel_streak = int(raws[-1].get("duelStreak") or 0)
    last_hk_vals = [int(p["lastLifetimeHK"]) for p in raws if p.get("lastLifetimeHK") is not None]
    out: dict[str, Any] = {
        "kills": kills,
        "matches": matches,
        "duels": duels,
        "duelStreak": duel_streak,
        "duelBestStreak": max(duel_best, duel_streak),
    }
    if last_hk_vals:
        out["lastLifetimeHK"] = max(last_hk_vals)
    if any(p.get("_dedupedV162") for p in raws):
        out["_dedupedV162"] = True
    return out


def _merge_hunter_pets(ordered: list[dict[str, Any]]) -> dict[str, Any] | None:
    """Lossless CRDT merge for v1.6.1+ Hunter Pets (roster, learnedSkills, tamedNotable, wishlist)."""
    raws = [b.get("hunterPets") for b in ordered if isinstance(b.get("hunterPets"), dict)]
    if not raws:
        return None

    roster: dict[str, dict[str, Any]] = {}
    uid_to_key: dict[str, str] = {}
    for hp in raws:
        raw_roster = hp.get("roster")
        if not isinstance(raw_roster, dict):
            continue
        for raw_key, rec in raw_roster.items():
            if not isinstance(rec, dict):
                continue
            pkey = str(raw_key)
            puid = str(rec.get("petUid") or "")
            if puid and puid in uid_to_key and uid_to_key[puid] != pkey:
                old_key = uid_to_key[puid]
                if old_key in roster:
                    roster[pkey] = roster.pop(old_key)
                uid_to_key[puid] = pkey
            elif puid:
                uid_to_key[puid] = pkey

            cur = roster.get(pkey)
            if not cur:
                roster[pkey] = copy.deepcopy(rec)
                continue

            merged = _merge_prefer_richer(cur, rec)
            for mono_max in ("level", "maxLevel", "activeSec", "killsTogether", "bossKillsTogether", "deaths", "lastSeenAt"):
                merged[mono_max] = max(int(cur.get(mono_max) or 0), int(rec.get(mono_max) or 0))
            min_lv_vals = [int(x.get("minLevel") or 0) for x in (cur, rec) if int(x.get("minLevel") or 0) > 0]
            if min_lv_vals:
                merged["minLevel"] = min(min_lv_vals)
            first_vals = [int(x.get("firstSeenAt") or 0) for x in (cur, rec) if int(x.get("firstSeenAt") or 0) > 0]
            if first_vals:
                merged["firstSeenAt"] = min(first_vals)
            tamed_vals = [int(x.get("tamedAt") or 0) for x in (cur, rec) if int(x.get("tamedAt") or 0) > 0]
            if tamed_vals:
                merged["tamedAt"] = min(tamed_vals)
            if int(rec.get("lastSeenAt") or 0) >= int(cur.get("lastSeenAt") or 0):
                for latest_k in ("status", "happiness", "loyalty", "diet", "attackSpeed", "name"):
                    if rec.get(latest_k) not in (None, ""):
                        merged[latest_k] = rec[latest_k]
            if rec.get("note"):
                merged["note"] = rec["note"]
            roster[pkey] = merged

    learned_skills: dict[str, Any] = {}
    for hp in raws:
        ls = hp.get("learnedSkills")
        if not isinstance(ls, dict):
            continue
        for sk, sv in ls.items():
            skey = str(sk)
            if isinstance(sv, dict):
                cur_d = learned_skills.get(skey)
                if not isinstance(cur_d, dict):
                    learned_skills[skey] = copy.deepcopy(sv)
                else:
                    for rk, rv in sv.items():
                        if isinstance(rv, bool):
                            cur_d[rk] = bool(cur_d.get(rk)) or rv
                        elif isinstance(rv, (int, float)):
                            cur_d[rk] = max(int(cur_d.get(rk) or 0), int(rv))
                        elif rv is not None:
                            cur_d[rk] = copy.deepcopy(rv)
            elif isinstance(sv, bool):
                learned_skills[skey] = bool(learned_skills.get(skey)) or sv
            elif isinstance(sv, (int, float)):
                learned_skills[skey] = max(int(learned_skills.get(skey) or 0), int(sv))
            elif sv is not None:
                learned_skills[skey] = copy.deepcopy(sv)

    tamed_notable: dict[Any, dict[str, Any]] = {}
    for hp in raws:
        tn = hp.get("tamedNotable")
        if not isinstance(tn, dict):
            continue
        for nid, rec in tn.items():
            if not isinstance(rec, dict):
                continue
            cur = tamed_notable.get(nid)
            if not cur:
                tamed_notable[nid] = copy.deepcopy(rec)
            else:
                merged_n = _merge_prefer_richer(cur, rec)
                at_vals = [int(x.get("at") or 0) for x in (cur, rec) if int(x.get("at") or 0) > 0]
                if at_vals:
                    merged_n["at"] = min(at_vals)
                tamed_notable[nid] = merged_n

    wishlist: dict[Any, Any] = {}
    for hp in raws:
        wl = hp.get("wishlist")
        if isinstance(wl, dict) and wl:
            wishlist = copy.deepcopy(wl)

    return {
        "roster": roster,
        "learnedSkills": learned_skills,
        "tamedNotable": tamed_notable,
        "wishlist": wishlist,
    }


def _merge_flight_durations(ordered_dbs: list[dict[str, Any]]) -> dict[str, int] | None:
    """Merge learned flight route durations (latest valid 5..650s value per route key)."""
    merged: dict[str, int] = {}
    has_any = False
    for d in ordered_dbs:
        fd = d.get("flightDurations")
        if isinstance(fd, dict):
            has_any = True
            for k, v in fd.items():
                if isinstance(v, (int, float)) and not isinstance(v, bool):
                    iv = int(round(v))
                    if 5 <= iv <= 650:
                        merged[str(k)] = iv
    return merged if has_any else None


def _merge_hunter_pet_discoveries(ordered_dbs: list[dict[str, Any]]) -> dict[int, dict[str, Any]] | None:
    """Merge account-wide organic WoW Forever wild beast discoveries (bounded to 200)."""
    merged: dict[int, dict[str, Any]] = {}
    has_any = False
    for d in ordered_dbs:
        disc = d.get("hunterPetDiscoveries")
        if not isinstance(disc, dict):
            continue
        has_any = True
        for raw_id, rec in disc.items():
            if not isinstance(rec, dict):
                continue
            try:
                nid = int(rec.get("npcId") or raw_id)
            except (TypeError, ValueError):
                continue
            if nid <= 0:
                continue
            cur = merged.get(nid)
            if not cur:
                merged[nid] = copy.deepcopy(rec)
            else:
                out = _merge_prefer_richer(cur, rec)
                d_vals = [int(x.get("discoveredAt") or 0) for x in (cur, rec) if int(x.get("discoveredAt") or 0) > 0]
                if d_vals:
                    out["discoveredAt"] = min(d_vals)
                out["lastSeenAt"] = max(int(cur.get("lastSeenAt") or 0), int(rec.get("lastSeenAt") or 0))
                merged[nid] = out
    if not has_any:
        return None
    if len(merged) > 200:
        keep = sorted(merged.keys(), key=lambda i: int(merged[i].get("lastSeenAt") or 0), reverse=True)[:200]
        merged = {i: merged[i] for i in sorted(keep)}
    return merged


def _merge_instance_entries(ordered_dbs: list[dict[str, Any]]) -> list[dict[str, Any]] | None:
    """Merge rolling 24h account-wide instance entry log used by the 5/hr & 30/24h lockout guard."""
    lists = [_as_list(d.get("instanceEntries")) for d in ordered_dbs if "instanceEntries" in d]
    if not lists:
        return None
    merged = _merge_event_list(
        lists,
        key_fn=lambda r: (int(r.get("t") or 0), str(r.get("name") or ""), str(r.get("char") or "")),
        sort_key_fn=lambda r: int(r.get("t") or 0),
        renumber_id=False,
    )
    if merged:
        latest_t = max(int(r.get("t") or 0) for r in merged)
        cutoff = latest_t - 86400
        merged = [r for r in merged if int(r.get("t") or 0) > cutoff][-60:]
    return merged


def _merge_dungeon_stats(ordered: list[dict[str, Any]]) -> dict[str, dict[str, Any]] | None:
    """Lossless CRDT merge for per-dungeon persistent entry/clear/time statistics."""
    raws = [b.get("dungeonStats") for b in ordered if isinstance(b.get("dungeonStats"), dict)]
    if not raws:
        return None
    merged: dict[str, dict[str, Any]] = {}
    for ds in raws:
        for dkey, rec in ds.items():
            if not isinstance(rec, dict):
                continue
            k = str(dkey)
            cur = merged.get(k)
            if not cur:
                merged[k] = copy.deepcopy(rec)
            else:
                out = _merge_prefer_richer(cur, rec)
                for mono_k in ("entries", "clears", "totalSec", "lastAt"):
                    out[mono_k] = max(int(cur.get(mono_k) or 0), int(rec.get(mono_k) or 0))
                merged[k] = out
    return merged


def _numbered_values(value: Any) -> dict[int, Any]:
    if isinstance(value, list):
        return dict(enumerate(value, start=1))
    if isinstance(value, dict):
        return {int(k): v for k, v in value.items() if str(k).isdigit()}
    return {}


def _merge_statistics(ordered: list[dict[str, Any]]) -> dict[str, Any]:
    """Use each statistic's own successful scan, not the profile or logout time."""
    values: dict[int, Any] = {}
    rows: dict[int, dict[str, Any]] = {}
    ranks: dict[int, tuple[int, bool]] = {}
    latest: dict[str, Any] = {}
    lifetime_ids = {sid for sid, _, _ in career_stats.METRICS.values()}
    for char in ordered:
        profile = char.get("serverProfile") or {}
        scan = profile.get("statSync") or {}
        if scan and int(scan.get("attemptedAt") or 0) >= int(latest.get("attemptedAt") or 0):
            latest = copy.deepcopy(scan)
        retained = _numbered_values(scan.get("retainedAt"))
        candidates = _numbered_values(profile.get("statMap"))
        detail = _as_dict_by_int(profile.get("statistics"), "id")
        for sid, row in detail.items():
            candidates.setdefault(sid, row.get("value"))
        for sid, raw in candidates.items():
            if raw is None or isinstance(raw, bool) or str(raw).strip() in ("", "--", "N/A"):
                continue
            if sid in lifetime_ids and career_stats.parse_count(raw) is None:
                continue
            if sid == 334 and gold.parse_money(raw) is None:
                continue
            rank = (int(retained.get(sid, scan.get("updatedAt")) or 0), sid not in retained)
            if sid in ranks and ranks[sid] > rank:
                continue
            values[sid], ranks[sid] = raw, rank
            # The UI keeps zeros in statMap and omits them from the detail list.
            row = detail.get(sid, rows.get(sid))
            if row and str(raw).strip() != "0":
                rows[sid] = {**copy.deepcopy(row), "value": raw}
            else:
                rows.pop(sid, None)

    out = {"statMap": values, "statistics": [rows[k] for k in sorted(rows)]}
    if latest:
        updated = int(latest.get("updatedAt") or 0)
        failed = not latest.get("received")
        retained_at = {
            sid: ts for sid, (ts, fresh) in ranks.items() if failed or not fresh or ts != updated
        }
        latest.update(retainedAt=retained_at, retained=len(retained_at), received=len(values) - len(retained_at))
        if retained_at and latest.get("status") == "ready":
            latest["status"] = "partial"
        out["statSync"] = latest
    return out


def _merge_milestones(
    ordered: list[dict[str, Any]],
) -> tuple[list[dict[str, Any]], dict[str, int], int | None]:
    """Notes support edits, deletions and pins. Other milestones are append-only."""
    deleted: dict[str, int] = {}
    for char in ordered:
        for key, when in (char.get("deletedNotes") or {}).items():
            deleted[key] = max(deleted.get(key, 0), int(when))

    def fingerprint(row: dict[str, Any]) -> tuple:
        key = note_key(row)
        if key:
            return ("custom_note", key)
        ms = extract_milestone_row(row)
        return (ms["type"], int(ms["occurredAt"] or 0), ms["title"])

    def resolve(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
        if note_key(a):
            winner = b if int(b.get("editedAt") or 0) >= int(a.get("editedAt") or 0) else a
            row = copy.deepcopy(winner)
            # A stale device may still refer to the original, colliding ID.
            remapped = winner if winner.get("noteKey") else (a if a.get("noteKey") else b)
            if remapped.get("noteKey") and remapped.get("id"):
                row["id"], row["noteKey"] = remapped["id"], remapped["noteKey"]
            return row
        if ("ty" in b and "type" not in b) != ("ty" in a and "type" not in a):
            return copy.deepcopy(b)
        return _merge_prefer_richer(a, b)

    featured = (ordered[-1].get("summary") or {}).get("featuredQuoteId")
    featured_key = next((
        note_key(row) for row in _as_list(ordered[-1].get("milestones"))
        if featured and row.get("id") == featured and note_key(row)
    ), None)
    merged = _merge_event_list(
        [identify_legacy_notes(_as_list(b.get("milestones")), b.get("nextEventId", 1)) for b in ordered],
        key_fn=fingerprint,
        sort_key_fn=lambda r: (int(extract_milestone_row(r)["occurredAt"] or 0), extract_milestone_row(r)["title"]),
        conflict_resolver=resolve,
        renumber_id=False,
    )
    next_id = max([int(b.get("nextEventId") or 1) for b in ordered] + [int(r.get("id") or 0) + 1 for r in merged])
    seen_ids: set[int] = set()
    kept = []
    pin = None
    for row in merged:
        key = note_key(row)
        if key:
            if key in deleted:
                continue
            if not row.get("id") or row["id"] in seen_ids:
                row["noteKey"] = key
                row["id"] = next_id
                next_id += 1
            seen_ids.add(row["id"])
            if featured_key == key:
                pin = row["id"]
        kept.append(row)
    return kept, deleted, pin


def _merge_character(bundles: list[dict[str, Any]]) -> dict[str, Any]:
    for key in ("classToken", "flavor"):
        values = {(b.get("meta") or {}).get(key) for b in bundles}
        if len(values - {None, ""}) > 1:
            raise ValueError(f"同一角色标识出现不同的 {key}，请检查是否混用了不同游戏版本的存档")
    # Sort bundles oldest -> newest so latest metadata/money naturally wins
    ordered = sorted(bundles, key=latest_char_timestamp)
    newest = ordered[-1]

    # 1. Meta (latest wins, preserve earliest createdAt & fill missing fields)
    meta: dict[str, Any] = {}
    for b in ordered:
        bm = b.get("meta")
        if isinstance(bm, dict):
            for mk, mv in bm.items():
                if mv is not None and (mk not in meta or not _is_empty_value(mv)):
                    meta[mk] = copy.deepcopy(mv)
    created_candidates = [int((b.get("meta") or {}).get("createdAt") or 0) for b in ordered]
    non_zero_created = [c for c in created_candidates if c > 0]
    if non_zero_created:
        meta["createdAt"] = min(non_zero_created)

    # 2. Append-only event streams (semantic fingerprint dedupe + richer-field preservation)
    sessions = _merge_event_list(
        [_as_list(b.get("sessions")) for b in ordered],
        key_fn=lambda r: str(r.get("sessionId") or f"{r.get('loginAt')}-{r.get('startLevel')}"),
        sort_key_fn=lambda r: int(r.get("loginAt") or 0),
        conflict_resolver=lambda a, b: {
            **_merge_prefer_richer(a, b),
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
        conflict_resolver=_resolve_level,
        renumber_id=False,
    )

    def _resolve_zone_row(a: dict[str, Any], b: dict[str, Any]) -> dict[str, Any]:
        za = extract_zone_session_row(a)
        zb = extract_zone_session_row(b)
        is_compact = ("s" in b and "activeSeconds" not in b) or ("a" in b and "enteredAt" not in b)
        out = copy.deepcopy(b) if is_compact != ("s" in a and "activeSeconds" not in a) else _merge_prefer_richer(a, b)
        max_left = max(int(za["leftAt"] or 0), int(zb["leftAt"] or 0))
        max_sec = max(za["activeSeconds"], zb["activeSeconds"])
        max_vis = max(za["visits"], zb["visits"])
        if is_compact:
            if "b" in out or max_left > 0:
                out["b"] = max_left
            out["s"] = max_sec
            if max_vis > 1 or "v" in out:
                out["v"] = max_vis
        else:
            out["leftAt"] = max_left
            out["activeSeconds"] = max_sec
            if "visits" in a or "visits" in b:
                out["visits"] = max_vis
        return out

    zone_sessions = _merge_event_list(
        [_as_list(b.get("zoneSessions")) for b in ordered],
        key_fn=lambda r: (
            extract_zone_session_row(r)["sessionId"],
            extract_zone_session_row(r)["mapId"],
            int(extract_zone_session_row(r)["enteredAt"] or 0),
            extract_zone_session_row(r)["level"],
            extract_zone_session_row(r)["zone"],
        ),
        sort_key_fn=lambda r: (
            int(extract_zone_session_row(r)["enteredAt"] or 0),
            extract_zone_session_row(r)["mapId"],
            extract_zone_session_row(r)["zone"],
        ),
        conflict_resolver=_resolve_zone_row,
    )

    quest_events = _merge_event_list(
        [_as_list(b.get("questEvents")) for b in ordered],
        key_fn=lambda r: (extract_quest_event_row(r)["questId"], extract_quest_event_row(r)["turnedInAt"]),
        sort_key_fn=lambda r: (extract_quest_event_row(r)["turnedInAt"], extract_quest_event_row(r)["questId"]),
        conflict_resolver=lambda a, b: (
            copy.deepcopy(b)
            if ("q" in b and "questId" not in b) != ("q" in a and "questId" not in a)
            else _merge_prefer_richer(a, b)
        ),
    )

    death_records = _merge_event_list(
        [_as_list(b.get("deathRecords")) for b in ordered],
        key_fn=_death_key,
        sort_key_fn=_death_key,
        conflict_resolver=_resolve_death,
    )

    gold_streams, uncertain_gold, gold_identity = _unrolled_ledgers(ordered)
    gold_ledger = _merge_event_list(
        gold_streams,
        key_fn=gold_identity,
        sort_key_fn=lambda r: extract_gold_row(r)["recordedAt"],
        conflict_resolver=_resolve_gold_row_conflict,
        preserve_repeats=True,
    )

    milestones, deleted_notes, featured_id = _merge_milestones(ordered)

    flight_records = _merge_event_list(
        [_as_list(b.get("flightRecords")) for b in ordered],
        key_fn=lambda r: (
            extract_flight_record_row(r)["startedAt"],
            extract_flight_record_row(r)["fromZone"],
            extract_flight_record_row(r)["toZone"],
        ),
        sort_key_fn=lambda r: extract_flight_record_row(r)["startedAt"],
        conflict_resolver=lambda a, b: (
            copy.deepcopy(b)
            if ("s" in b and "startedAt" not in b) != ("s" in a and "startedAt" not in a)
            else _merge_prefer_richer(a, b)
        ),
    )

    legacy_unlocks = _merge_event_list(
        [_as_list(b.get("legacyUnlocks")) for b in ordered],
        key_fn=lambda r: (int(r.get("achievementId") or 0), str(r.get("name") or "")),
        sort_key_fn=lambda r: int(r.get("unlockedAt") or 0),
    )

    gear_history = _merge_event_list(
        [_as_list(b.get("gearHistory")) for b in ordered],
        key_fn=lambda r: (
            int(r.get("occurredAt") or r.get("equippedAt") or 0),
            int(r.get("level") or 0),
            int(r.get("slotId") or 0) or str(r.get("slotName") or ""),
            int(r.get("itemId") or 0),
            bool(r.get("unequipped")),
        ),
        sort_key_fn=lambda r: int(r.get("occurredAt") or r.get("equippedAt") or 0),
        preserve_repeats=True,
    )

    # 3. Combat stats (idempotent max per date|level|map|npc key)
    combat_stats: dict[str, int] = {}
    for b in ordered:
        cs = b.get("combatStats")
        if isinstance(cs, dict):
            for k, v in cs.items():
                combat_stats[str(k)] = max(combat_stats.get(str(k), 0), int(v or 0))

    # 4. Party companions (v1.3.0 / v1.4.0 / Schema v8 compact deep merge)
    party_time: dict[str, dict[str, Any]] = {}
    for b in ordered:
        pt = b.get("partyTime")
        if isinstance(pt, dict):
            for name, rec in pt.items():
                if not isinstance(rec, dict):
                    continue
                cur = party_time.get(name)
                if not cur:
                    cloned = copy.deepcopy(rec)
                    if "runs" in cloned:
                        cloned["runs"] = _merge_party_runs([], cloned.get("runs"))
                    elif "r" in cloned:
                        cloned["r"] = _merge_party_runs([], cloned.get("r"))
                    party_time[name] = cloned
                else:
                    c_norm = extract_party_companion(cur)
                    r_norm = extract_party_companion(rec)
                    is_compact = ("s" in rec and "seconds" not in rec)
                    was_compact = ("s" in cur and "seconds" not in cur)
                    merged_ally = copy.deepcopy(rec) if (is_compact != was_compact) else _merge_prefer_richer(cur, rec)

                    k_sec = "s" if is_compact else "seconds"
                    k_first = "f" if is_compact else "firstSeen"
                    k_last = "l" if is_compact else "lastSeen"
                    k_lv = "lv" if is_compact else "level"
                    k_runs = "r" if is_compact else "runs"
                    k_dr = "dr" if is_compact else "dungeonRuns"
                    k_bk = "bk" if is_compact else "bossKillsTogether"
                    k_ld = "ld" if is_compact else "lastDungeon"
                    k_lda = "lda" if is_compact else "lastDungeonAt"
                    k_ldk = "ldk" if is_compact else "lastDungeonKind"
                    k_note = "nt" if is_compact else "note"
                    id_map = (
                        (("nm", "name"), ("id", "guid"), ("c", "className"), ("ct", "classToken"), ("g", "guild"), ("z", "lastZone"))
                        if is_compact
                        else (("name", "name"), ("guid", "guid"), ("className", "className"), ("classToken", "classToken"), ("guild", "guild"), ("lastZone", "lastZone"))
                    )

                    merged_ally[k_sec] = max(c_norm["seconds"], r_norm["seconds"])
                    first_candidates = [x for x in (c_norm["firstSeen"], r_norm["firstSeen"]) if x > 0]
                    if first_candidates:
                        merged_ally[k_first] = min(first_candidates)
                    cur_seen = c_norm["lastSeen"]
                    rec_seen = r_norm["lastSeen"]
                    merged_ally[k_last] = max(cur_seen, rec_seen)
                    if not is_compact and ("lastAt" in cur or "lastAt" in rec):
                        merged_ally["lastAt"] = max(int(cur.get("lastAt") or 0), int(rec.get("lastAt") or 0))
                    max_lv = max(c_norm["level"], r_norm["level"])
                    if max_lv > 0 or k_lv in cur or k_lv in rec:
                        merged_ally[k_lv] = max_lv

                    for out_k, norm_k in id_map:
                        val_new = r_norm[norm_k]
                        val_old = c_norm[norm_k]
                        if rec_seen >= cur_seen:
                            if val_new:
                                merged_ally[out_k] = val_new
                            elif val_old and not merged_ally.get(out_k):
                                merged_ally[out_k] = val_old
                        else:
                            if val_old:
                                merged_ally[out_k] = val_old
                            elif val_new and not merged_ally.get(out_k):
                                merged_ally[out_k] = val_new

                    if r_norm["note"]:
                        merged_ally[k_note] = r_norm["note"]
                    elif c_norm["note"] and not merged_ally.get(k_note):
                        merged_ally[k_note] = c_norm["note"]

                    if c_norm["runs"] is not None or r_norm["runs"] is not None:
                        runs = _merge_party_runs(c_norm["runs"], r_norm["runs"])
                        merged_ally[k_runs] = runs
                        merged_ally[k_dr] = max(c_norm["dungeonRuns"], r_norm["dungeonRuns"], len(runs))
                        merged_ally[k_bk] = max(
                            c_norm["bossKillsTogether"],
                            r_norm["bossKillsTogether"],
                            sum(int(r.get("bosses") or 0) for r in runs),
                        )
                    else:
                        if c_norm["dungeonRuns"] > 0 or r_norm["dungeonRuns"] > 0 or k_dr in cur or k_dr in rec:
                            merged_ally[k_dr] = max(c_norm["dungeonRuns"], r_norm["dungeonRuns"])
                        if c_norm["bossKillsTogether"] > 0 or r_norm["bossKillsTogether"] > 0 or k_bk in cur or k_bk in rec:
                            merged_ally[k_bk] = max(c_norm["bossKillsTogether"], r_norm["bossKillsTogether"])

                    cur_dat = c_norm["lastDungeonAt"]
                    rec_dat = r_norm["lastDungeonAt"]
                    if rec_dat > 0 and rec_dat >= cur_dat:
                        merged_ally[k_lda] = rec_dat
                        if r_norm["lastDungeon"]:
                            merged_ally[k_ld] = r_norm["lastDungeon"]
                        if r_norm["lastDungeonKind"]:
                            merged_ally[k_ldk] = r_norm["lastDungeonKind"]
                    elif cur_dat > 0:
                        merged_ally[k_lda] = cur_dat
                        if c_norm["lastDungeon"] and not merged_ally.get(k_ld):
                            merged_ally[k_ld] = c_norm["lastDungeon"]
                        if c_norm["lastDungeonKind"] and not merged_ally.get(k_ldk):
                            merged_ally[k_ldk] = c_norm["lastDungeonKind"]
                    party_time[name] = merged_ally

    # 5. Legacy snapshot (monotonic progress per achievementId + preserve newer metadata fields)
    legacy_map: dict[int, dict[str, Any]] = {}
    for b in ordered:
        for lc in _as_list(b.get("legacySnapshot")):
            aid = int(lc.get("id") or 0)
            if aid <= 0:
                continue
            cur = legacy_map.get(aid)
            if cur:
                legacy_map[aid] = _merge_legacy_entry(cur, lc)
            else:
                cloned_lc = copy.deepcopy(lc)
                if "doneNames" in cloned_lc:
                    cloned_lc["doneNames"] = _as_str_list(cloned_lc.get("doneNames"))
                if "missing" in cloned_lc and isinstance(cloned_lc.get("missing"), dict) and not cloned_lc["missing"]:
                    cloned_lc["missing"] = []
                legacy_map[aid] = cloned_lc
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
                    cloned_cat = copy.deepcopy(cat)
                    col = int(cloned_cat.get("collected") or 0)
                    tot = int(cloned_cat.get("total") or 0)
                    cloned_cat["pct"] = int((col / tot) * 100 + 0.5) if tot > 0 else 0
                    armory_cats[cid] = cloned_cat
                else:
                    merged_cat = _merge_prefer_richer(cur, cat)
                    col = max(int(cur.get("collected") or 0), int(cat.get("collected") or 0))
                    tot = max(int(cur.get("total") or 0), int(cat.get("total") or 0))
                    merged_cat["collected"] = col
                    merged_cat["total"] = tot
                    merged_cat["pct"] = int((col / tot) * 100 + 0.5) if tot > 0 else 0
                    armory_cats[cid] = merged_cat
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

    # 7. Gear catalog (per itemId, with v7 and compact v8 on different devices)
    gear_catalog = _merge_gear_catalog(ordered)

    # 7B. Server-side Career Profile (reputations, professions, PvP, collections, completed quests)
    server_profile: dict[str, Any] = {}
    sp_updated = 0
    sp_quests = 0
    sp_reps: dict[int, dict[str, Any]] = {}
    sp_profs: dict[str, dict[str, Any]] = {}
    sp_recipes: dict[str, int] = {}
    sp_pvp = {"lifetimeHK": 0, "rankNumber": 0, "rankName": "无军衔", "rankProgress": 0}
    sp_collections: dict[str, dict[str, Any]] = {}
    sp_stats = _merge_statistics(ordered)
    sp_bosses: dict[int, dict[str, Any]] = {}
    sp_snapshots: dict[str, Any] = {}
    sp_extra: dict[str, Any] = {}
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
        for bs in _as_list(sp.get("bosses")):
            bid = int(bs.get("id") or 0)
            if bid <= 0:
                continue
            cur = sp_bosses.get(bid)
            if not cur or int(bs.get("kills") or 0) >= int(cur.get("kills") or 0):
                sp_bosses[bid] = copy.deepcopy(bs)
        snaps = sp.get("statSnapshots")
        if isinstance(snaps, dict) and snaps:
            for sk, sv in snaps.items():
                if sk == "daily" and isinstance(sv, dict):
                    cur_d = sp_snapshots.get("daily")
                    if not isinstance(cur_d, dict) or str(sv.get("date") or "") >= str(cur_d.get("date") or ""):
                        sp_snapshots["daily"] = copy.deepcopy(sv)
                elif sk == "level" and isinstance(sv, dict):
                    cur_l = sp_snapshots.get("level")
                    if not isinstance(cur_l, dict) or int(sv.get("level") or 0) >= int(cur_l.get("level") or 0):
                        sp_snapshots["level"] = copy.deepcopy(sv)
                else:
                    sp_snapshots[sk] = _deep_merge_unknown(sp_snapshots.get(sk), sv)
        for ek, ev in sp.items():
            if ek not in _KNOWN_SERVER_PROFILE_KEYS:
                sp_extra[ek] = _deep_merge_unknown(sp_extra.get(ek), ev)

    if any(b.get("serverProfile") for b in ordered):
        for nm, pr in sp_profs.items():
            pr["recipesKnown"] = max(int(pr.get("recipesKnown") or 0), sp_recipes.get(nm, 0))
        server_profile = {
            "updatedAt": sp_updated,
            "completedQuestsTotal": sp_quests,
            "reputations": sorted(
                sp_reps.values(),
                key=lambda x: (-int(x.get("standing") or 0), -int(x.get("value") or 0), str(x.get("name") or "")),
            ),
            "professions": [sp_profs[k] for k in sorted(sp_profs.keys())],
            "recipeCounts": sp_recipes,
            "pvp": sp_pvp,
            "collections": sp_collections,
            **sp_stats,
            "bosses": sorted(
                sp_bosses.values(),
                key=lambda x: (0 if int(x.get("kills") or 0) > 0 else 1, int(x.get("order") or 999), int(x.get("id") or 0)),
            ),
            "statSnapshots": sp_snapshots,
            **sp_extra,
        }

    # 7C. Personal Goals (newest active + union completed history)
    goals_history_map: dict[tuple[Any, ...], dict[str, Any]] = {}
    newest_goals: dict[str, Any] = {}
    for b in ordered:
        gb = b.get("goals")
        if not isinstance(gb, dict):
            continue
        newest_goals = copy.deepcopy(gb)
        for h in _as_list(gb.get("history")):
            key = (int(h.get("completedAt") or 0), str(h.get("kind") or ""), str(h.get("title") or ""))
            goals_history_map[key] = copy.deepcopy(h)
    merged_goals = {
        "active": newest_goals.get("active"),
        "hudDisplay": newest_goals.get("hudDisplay", True),
        "history": sorted(goals_history_map.values(), key=lambda x: int(x.get("completedAt") or 0)),
    }

    # 7D. A corrected death may move from one rival to another or be undone.
    # Keep the largest historical remainder, then add each winning attribution
    # exactly once. A legacy killer name alone never identifies a player.
    linked: dict[str, list[dict[str, Any]]] = defaultdict(list)
    removed_at: dict[str, int] = {}
    for raw in death_records:
        death = extract_death_record_row(raw)
        key = death["rivalKey"]
        if not key:
            continue
        if death["rivalRemoved"]:
            removed_at[key] = max(removed_at.get(key, 0), death["rivalUpdatedAt"] or death["diedAt"])
        else:
            linked[key].append(death)
    merged_rivals: dict[str, dict[str, Any]] = {}
    historical: Counter[str] = Counter()
    revised_keys = set(linked)
    for b in ordered:
        rb = b.get("rivals")
        if not isinstance(rb, dict):
            continue
        attributed: Counter[str] = Counter()
        stale_keys = set()
        for raw in _as_list(b.get("deathRecords")):
            row = extract_death_record_row(raw)
            key = row["rivalKey"]
            if not key or row["rivalRemoved"]:
                continue
            attributed[key] += 1
            # A proximity sighting can update lastSeenAt on a stale device.
            # Its old, still-active attribution predates the explicit removal.
            if key in removed_at and (row["rivalUpdatedAt"] or row["diedAt"]) <= removed_at[key]:
                stale_keys.add(key)
        revised_keys.update(attributed)
        for rkey_raw, rec in rb.items():
            if not isinstance(rec, dict) or not rec.get("name"):
                continue
            rkey = str(rkey_raw).lower()
            if rkey in stale_keys or (rkey in removed_at and int(rec.get("lastSeenAt") or 0) <= removed_at[rkey]):
                continue
            historical[rkey] = max(historical[rkey], int(rec.get("deaths") or 0) - attributed[rkey])
            cur = merged_rivals.get(rkey)
            if not cur:
                merged_rivals[rkey] = copy.deepcopy(rec)
            else:
                merged_r = _merge_prefer_richer(cur, rec)
                merged_r["kills"] = max(int(cur.get("kills") or 0), int(rec.get("kills") or 0))
                seen = (int(row.get("firstSeenAt") or 0) for row in (cur, rec))
                merged_r["firstSeenAt"] = min((ts for ts in seen if 0 < ts <= MAX_UNIX_SECONDS), default=0)
                if int(rec.get("lastSeenAt") or 0) >= int(cur.get("lastSeenAt") or 0):
                    merged_r["lastSeenAt"] = int(rec.get("lastSeenAt") or 0)
                    if rec.get("lastZone"):
                        merged_r["lastZone"] = rec["lastZone"]
                if int(rec.get("level") or 0) > int(cur.get("level") or 0):
                    merged_r["level"] = int(rec["level"])
                for fld in ("classToken", "className", "race", "guild", "note"):
                    if rec.get(fld):
                        merged_r[fld] = rec[fld]
                merged_r["manual"] = bool(cur.get("manual")) or bool(rec.get("manual"))
                merged_rivals[rkey] = merged_r

    for key, rows in linked.items():
        if key not in merged_rivals:
            merged_rivals[key] = {
                "name": rows[-1]["killerName"], "kills": 0,
                "firstSeenAt": rows[0]["diedAt"], "lastSeenAt": rows[-1]["diedAt"],
                "lastZone": rows[-1]["zone"],
            }
    for key, rec in list(merged_rivals.items()):
        rec["deaths"] = historical[key] + len(linked.get(key, ()))
        if key in revised_keys and not any(rec.get(f) for f in ("deaths", "kills", "manual", "note")):
            del merged_rivals[key]

    # 7E. Level Gear Snapshots (v1.5.0 Time Mirror Lv.1-60)
    level_snapshots = _merge_level_snapshots(ordered)

    # 7F. Wax-Seal Stamp Book Tiers (v1.5.0 monotonic max per stampId) & Equipped Cover Stamps
    stamp_tiers: dict[str, int] = {}
    has_stamp_tiers = False
    for b in ordered:
        st = b.get("stampTiers")
        if isinstance(st, dict):
            has_stamp_tiers = True
            for sid, tier in st.items():
                s_key = str(sid)
                stamp_tiers[s_key] = max(stamp_tiers.get(s_key, 0), int(tier or 0))

    equipped_stamps: list[str] | None = None
    for b in ordered:
        if "equippedStamps" in b and b["equippedStamps"] is not None:
            equipped_stamps = _as_str_list(b.get("equippedStamps"))[:3]

    # 7G. Alt Character Sheet Snapshot (v1.4.0 Warband / 群英族谱)
    char_sheet = _merge_char_sheet(ordered)

    # 7H. Recent Loot Origins (v1.2.6 bounded to latest 80 itemIds)
    recent_loot_origins: dict[int, dict[str, Any]] = {}
    for b in ordered:
        rlo = _as_dict_by_int(b.get("recentLootOrigins"))
        for iid, entry in rlo.items():
            if iid <= 0:
                continue
            cur = recent_loot_origins.get(iid)
            if not cur or int(entry.get("at") or 0) >= int(cur.get("at") or 0):
                recent_loot_origins[iid] = copy.deepcopy(entry)
    if len(recent_loot_origins) > 80:
        keep_ids = sorted(
            recent_loot_origins.keys(),
            key=lambda i: int(recent_loot_origins[i].get("at") or 0),
            reverse=True,
        )[:80]
        recent_loot_origins = {i: recent_loot_origins[i] for i in sorted(keep_ids)}

    # 8. Summary reconciliation (monotonic maxima + latest balance)
    newest_sum = copy.deepcopy(newest.get("summary") or {})
    if featured_id is not None:
        newest_sum["featuredQuoteId"] = featured_id
    else:
        newest_sum.pop("featuredQuoteId", None)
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
            sum(extract_flight_record_row(fl)["durationSec"] for fl in flight_records),
        ),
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
    # Collect before deduplication, archival and snapshot selection can discard
    # valid evidence. Never attach another device's level or logout time.
    peak = max((p for b in ordered for p in gold.observations(b)), key=gold.Balance.rank, default=None)
    for field in ("highestGoldSeen", "highestGoldLevel", "highestGoldAt"):
        summary.pop(field, None)
    if peak is not None:
        summary["highestGoldSeen"] = peak.copper
        if peak.level:
            summary["highestGoldLevel"] = peak.level
        if peak.at:
            summary["highestGoldAt"] = peak.at
    # A later logout may have no fresh money/played reply. Keep each value
    # paired with its own verification date. Zero is a valid observed balance.
    for stamp, metric in (("moneyVerifiedAt", "lastMoney"), ("playedVerifiedAt", "totalPlayedSec")):
        candidates = [b["summary"] for b in ordered if (b.get("summary") or {}).get(metric) is not None]
        if not candidates:
            continue
        best = max(reversed(candidates), key=lambda s: int(s.get(stamp) or 0))
        if int(best.get(stamp) or 0) > 0:
            summary[metric], summary[stamp] = best[metric], best[stamp]
            if metric == "totalPlayedSec" and best.get("currentLevel") == max_level:
                summary["levelPlayedSec"] = best.get("levelPlayedSec", level_played)
        elif metric == "lastMoney":
            summary[metric] = best[metric]
    for mono_sum_key in ("legacyPointsTotal", "legacyPointsCompleted", "zoneExploreTotal", "zoneExploreCompleted"):
        if any(mono_sum_key in (b.get("summary") or {}) for b in ordered):
            summary[mono_sum_key] = max(int((b.get("summary") or {}).get(mono_sum_key) or 0) for b in ordered)

    # Schema v8 summary rollups: zoneTimeTotals, rolledUpGold, rolledUpSessions
    sum_zone_totals = _merge_zone_time_totals([(b.get("summary") or {}).get("zoneTimeTotals") for b in ordered])
    if sum_zone_totals or any("zoneTimeTotals" in (b.get("summary") or {}) for b in ordered):
        summary["zoneTimeTotals"] = sum_zone_totals
    # One stream has occupied two different paths over the addon's lifetime.
    # Reconcile it once so the Lua client and the companion see the same totals.
    rolled_gold = _merge_rolled_up_gold([gold.rollup(b) for b in ordered])
    if uncertain_gold or (not _rollup_cutoff(rolled_gold) and extract_rolled_up_gold_categories(rolled_gold)):
        rolled_gold["unverified"] = True
    if rolled_gold or any("rolledUpGold" in (b.get("summary") or {}) for b in ordered):
        summary["rolledUpGold"] = rolled_gold
    if any(isinstance((b.get("summary") or {}).get("rolledUpSessions"), dict) for b in ordered):
        rs_merged: dict[str, int] = {}
        for b in ordered:
            rs = (b.get("summary") or {}).get("rolledUpSessions")
            if isinstance(rs, dict):
                for rk, rv in rs.items():
                    if isinstance(rv, (int, float)) and not isinstance(rv, bool):
                        rs_merged[str(rk)] = max(rs_merged.get(str(rk), 0), int(rv))
        summary["rolledUpSessions"] = rs_merged

    # Schema v8 char-level rollups & compact per-char exploreState
    char_zone_totals = _merge_zone_time_totals([b.get("zoneTimeTotals") for b in ordered])
    explore_state = _merge_explore_state(ordered)
    pvp_data = _merge_pvp_data(ordered)
    hunter_pets = _merge_hunter_pets(ordered)
    dungeon_stats = _merge_dungeon_stats(ordered)

    max_next_id = max(
        [int(b.get("nextEventId") or 1) for b in ordered]
        + [
            len(zone_sessions) + 1,
            len(quest_events) + 1,
            len(death_records) + 1,
            len(gold_ledger) + 1,
            len(milestones) + 1,
            max((int(m.get("id") or 0) for m in milestones), default=0) + 1,
            len(flight_records) + 1,
            len(legacy_unlocks) + 1,
            len(gear_history) + 1,
        ]
    )

    result: dict[str, Any] = {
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

    if deleted_notes or any("deletedNotes" in b for b in ordered):
        result["deletedNotes"] = deleted_notes
    if level_snapshots or any("levelSnapshots" in b for b in ordered):
        result["levelSnapshots"] = level_snapshots
    if has_stamp_tiers:
        result["stampTiers"] = stamp_tiers
    if equipped_stamps is not None:
        result["equippedStamps"] = equipped_stamps
    if char_sheet or any("charSheet" in b for b in ordered):
        result["charSheet"] = char_sheet
    if recent_loot_origins or any("recentLootOrigins" in b for b in ordered):
        result["recentLootOrigins"] = recent_loot_origins
    if explore_state is not None or any("exploreState" in b for b in ordered):
        result["exploreState"] = explore_state if explore_state is not None else {}
    if any("rolledUpGold" in b for b in ordered):
        result["rolledUpGold"] = copy.deepcopy(rolled_gold)
    if char_zone_totals or any("zoneTimeTotals" in b for b in ordered):
        result["zoneTimeTotals"] = char_zone_totals
    if pvp_data is not None:
        result["pvpData"] = pvp_data
    if hunter_pets is not None:
        result["hunterPets"] = hunter_pets
    if dungeon_stats is not None:
        result["dungeonStats"] = dungeon_stats

    # 9. Forward-compatible pass-through for any future/unknown per-character keys
    for b in ordered:
        for k, v in b.items():
            if k in _KNOWN_CHAR_KEYS or v is None:
                continue
            result[k] = _deep_merge_unknown(result.get(k), v)

    return result


def merge_saved_variables_dicts(dbs: list[dict[str, Any]]) -> dict[str, Any]:
    """Merge multiple ForeverTaleDB / AzerothChronicleDB dictionaries losslessly."""
    valid = [d for d in dbs if isinstance(d, dict)]
    if not valid:
        return {"schemaVersion": 8, "addonVersion": __version__, "settings": {}, "characters": {}}

    # Sort oldest -> newest so latest device settings & addonVersion win deterministically
    ordered_dbs = sorted(valid, key=_latest_db_timestamp)

    merged_settings: dict[str, Any] = {}
    max_schema = 5
    addon_ver = __version__
    char_groups: dict[str, list[dict[str, Any]]] = {}
    latest_audit: dict[str, Any] | None = None
    latest_audit_at = -1
    extra_root: dict[str, Any] = {}

    for d in ordered_dbs:
        max_schema = max(max_schema, int(d.get("schemaVersion") or 0))
        if d.get("addonVersion"):
            addon_ver = str(d["addonVersion"])
        if isinstance(d.get("settings"), dict):
            for sk, sv in d["settings"].items():
                if isinstance(merged_settings.get(sk), dict) and isinstance(sv, dict):
                    merged_settings[sk] = _deep_merge_unknown(merged_settings[sk], sv)
                else:
                    merged_settings[sk] = copy.deepcopy(sv)
        chars = d.get("characters")
        if isinstance(chars, dict):
            for guid, cdata in chars.items():
                if isinstance(cdata, dict):
                    char_groups.setdefault(str(guid), []).append(cdata)
        audit = d.get("auditReport")
        if isinstance(audit, dict) and audit:
            at = int(audit.get("auditedAt") or 0)
            if at >= latest_audit_at:
                latest_audit_at = at
                latest_audit = copy.deepcopy(audit)
        for rk, rv in d.items():
            if rk in _KNOWN_ROOT_KEYS or rv is None:
                continue
            extra_root[rk] = _deep_merge_unknown(extra_root.get(rk), rv)

    merged_chars = {guid: _merge_character(bundles) for guid, bundles in char_groups.items()}
    result: dict[str, Any] = {
        "schemaVersion": max_schema,
        "addonVersion": addon_ver,
        "settings": merged_settings,
        "characters": merged_chars,
    }

    saved_outfits = _merge_saved_outfits(ordered_dbs)
    if saved_outfits or any("savedOutfits" in d for d in ordered_dbs):
        result["savedOutfits"] = saved_outfits
    account_heritage, account_heritage_cats = _merge_account_heritage_and_cats(ordered_dbs)
    if account_heritage is not None or any("accountHeritage" in d for d in ordered_dbs):
        result["accountHeritage"] = account_heritage if account_heritage is not None else {}
    if account_heritage_cats is not None or any("accountHeritageCats" in d for d in ordered_dbs):
        result["accountHeritageCats"] = account_heritage_cats if account_heritage_cats is not None else []
    if latest_audit is not None:
        result["auditReport"] = latest_audit
    flight_durations = _merge_flight_durations(ordered_dbs)
    if flight_durations is not None:
        result["flightDurations"] = flight_durations
    hunter_pet_discoveries = _merge_hunter_pet_discoveries(ordered_dbs)
    if hunter_pet_discoveries is not None:
        result["hunterPetDiscoveries"] = hunter_pet_discoveries
    instance_entries = _merge_instance_entries(ordered_dbs)
    if instance_entries is not None:
        result["instanceEntries"] = instance_entries
    for rk, rv in extra_root.items():
        result[rk] = rv

    return result


def load_db_from_lua_file(path: Path) -> dict[str, Any]:
    return parse_journal(path.read_bytes(), for_merge=True)[1]


@contextmanager
def _staged_file(target: Path, raw: bytes) -> Iterator[Path]:
    """Place complete bytes on the destination filesystem, never truncate a live file."""
    stage = tempfile.NamedTemporaryFile(dir=target.parent, prefix=".ft-", delete=False)
    temp = Path(stage.name)
    try:
        with stage:
            stage.write(raw)
            stage.flush()
            os.fsync(stage.fileno())
        yield temp
    finally:
        temp.unlink(missing_ok=True)


# ============================================================================
# 3. WoW Running Safety Check, Rolling Backups & Private Git Sync Orchestrator
# ============================================================================


def is_wow_running() -> bool:
    """Return True if World of Warcraft appears to be running (prevents clobbered write-back)."""
    system = platform.system().lower()
    try:
        if system == "darwin":
            res = subprocess.run(
                ["pgrep", "-if", "(^|/)World of Warcraft( Classic)?( |$)"], capture_output=True, text=True,
            )
            return res.returncode != 1
        if system == "windows":
            res = subprocess.run(["tasklist", "/FI", "IMAGENAME eq Wow*"], capture_output=True)
            return res.returncode != 0 or any(
                name in res.stdout.lower() for name in (b"wowclassic.exe", b"wow.exe", b"wowclassic_t.exe")
            )
    except OSError:
        return True  # Unable to determine whether the game is running. Skip write-back.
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


def _ensure_git_exclude(repo_dir: Path, pattern: str) -> None:
    """Ensure local-only backup directory is ignored in git status without mutating tracked files."""
    exclude_file = repo_dir / ".git" / "info" / "exclude"
    if not exclude_file.parent.exists():
        return
    try:
        existing = exclude_file.read_text(encoding="utf-8", errors="ignore") if exclude_file.exists() else ""
        lines = [ln.strip() for ln in existing.splitlines()]
        if pattern not in lines:
            prefix = "" if (not existing or existing.endswith("\n")) else "\n"
            exclude_file.write_text(f"{existing}{prefix}{pattern}\n", encoding="utf-8")
    except OSError:
        pass


def _save_rolling_backup(
    original: bytes,
    backup_root: Path,
    device_name: str,
    max_keep: int = DEFAULT_MAX_ROLLING_BACKUPS,
) -> Path:
    """Save a timestamped pre-write-back backup copy and retain the latest max_keep copies."""
    dev_dir = backup_root / device_name
    dev_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    dest = dev_dir / f"ForeverTale-{stamp}.lua"
    seq = 1
    while dest.exists():
        dest = dev_dir / f"ForeverTale-{stamp}-{seq:02d}.lua"
        seq += 1
    with _staged_file(dest, original) as staged:
        os.replace(staged, dest)

    # Prune oldest backups beyond max_keep (sorted lexicographically by timestamp filename)
    all_backups = sorted(dev_dir.glob("ForeverTale-*.lua"))
    if max_keep > 0 and len(all_backups) > max_keep:
        for stale in all_backups[: len(all_backups) - max_keep]:
            try:
                stale.unlink()
            except OSError:
                pass
    return dest


def sync_multi_pc(
    sync_dir: Path = DEFAULT_SYNC_REPO,
    lua_path: Path | None = None,
    device_name: str | None = None,
    use_git: bool = False,
    write_back: bool = True,
    force_while_running: bool = False,
    db_path: Path = DEFAULT_DB_PATH,
    max_backups: int = DEFAULT_MAX_ROLLING_BACKUPS,
) -> dict[str, Any]:
    """Run one complete bidirectional multi-PC lossless sync cycle."""
    sync_dir = sync_dir.expanduser().resolve()
    snap_dir = sync_dir / "snapshots"
    merged_dir = sync_dir / "merged"
    backup_dir = sync_dir / "backups"
    snap_dir.mkdir(parents=True, exist_ok=True)
    merged_dir.mkdir(parents=True, exist_ok=True)

    dev = _sanitize_device_name(device_name or socket.gethostname())

    if lua_path is None:
        discovered = discover_saved_variables()
        if not discovered:
            raise RuntimeError("未在本机找到 ForeverTale.lua 或 AzerothChronicle.lua，请先至少运行一次游戏或用 --lua-path 指定。")
        if len(discovered) != 1:
            raise RuntimeError("发现多个账号或游戏版本，请用 --lua-path 指定要同步的账号存档。")
        lua_path = discovered[0]
    lua_path = lua_path.expanduser().resolve()
    target_lua = lua_path.with_name("ForeverTale.lua")
    if write_back and target_lua != lua_path and target_lua.exists():
        raise RuntimeError("目标目录已有 ForeverTale.lua，请用 --lua-path 指向该文件，避免旧档覆盖新档。")
    original = lua_path.read_bytes()
    local_db = parse_journal(original, for_merge=True)[1]

    if use_git:
        if not (sync_dir / ".git").exists():
            raise RuntimeError(
                f"同步目录 {sync_dir} 尚未初始化为 Git 仓库。请先 clone 你的私有仓库到该目录，或去掉 --git 使用本地目录模式。"
            )
        _ensure_git_exclude(sync_dir, "backups/")
        pull = _run_git(sync_dir, "pull", "--rebase", "--autostash", check=False)
        ignorable_pull_msgs = (
            "no tracking information",
            "couldn't find remote ref",
            "no such ref was fetched",
            "does not have any commits yet",
        )
        if pull.returncode != 0 and not any(m in pull.stderr for m in ignorable_pull_msgs):
            raise RuntimeError(f"git pull 失败：{pull.stderr.strip()}")

    # Validate all inputs before replacing the last good snapshot or master.
    local_snap = snap_dir / f"{dev}.lua"
    dbs: list[dict[str, Any]] = []
    sources: list[str] = []
    merged_master = merged_dir / "ForeverTale.lua"
    if lua_path.parent in (snap_dir, merged_dir):
        raise RuntimeError("请使用独立的本机账号存档，不能直接指定同步目录中的快照或总档。")
    if merged_master.exists():
        dbs.append(load_db_from_lua_file(merged_master))
        sources.append("merged/ForeverTale.lua")

    for sf in sorted(snap_dir.glob("*.lua")):
        if sf == local_snap and merged_master.exists():
            continue
        dbs.append(load_db_from_lua_file(sf))
        sources.append(f"snapshots/{sf.name}")
    dbs.append(local_db)
    sources.append(f"snapshots/{local_snap.name}")

    merged_db = merge_saved_variables_dicts(dbs)
    rendered = dump_saved_variables(merged_db, "ForeverTaleDB").encode("utf-8")
    with _staged_file(local_snap, original) as snap, _staged_file(merged_master, rendered) as master:
        # Re-parse and ingest the actual serialized bytes first. An invalid
        # merge or failed SQLite transaction cannot overwrite either Lua file.
        sqlite_summary = sync_lua_file(master, db_path, merged=True)
        os.replace(master, merged_master)
        os.replace(snap, local_snap)

    wrote_back = False
    skipped_reason = ""
    rolling_backup_path: Path | None = None
    def source_changed() -> bool:
        return (lua_path != target_lua and target_lua.exists()) or lua_path.read_bytes() != original

    if write_back:
        if not force_while_running and is_wow_running():
            skipped_reason = "无法确认魔兽世界已退出，已跳过写回本地 WTF。退出游戏后请重新同步。"
        elif source_changed():
            skipped_reason = "同步过程中本地存档已变化，已跳过写回。请重新同步。"
        else:
            with _staged_file(target_lua, rendered) as stage:
                rolling_backup_path = _save_rolling_backup(original, backup_dir, dev, max_keep=max_backups)
                backup = lua_path.with_suffix(".lua.bak")
                # The game's .bak can be the only surviving copy of recent
                # events after another client restored a stale master.
                prior = backup.read_bytes() if backup.exists() else None
                if prior and prior != original:
                    _save_rolling_backup(prior, backup_dir / dev, "previous", max_keep=max_backups)
                with _staged_file(backup, original) as staged_backup:
                    current_backup = backup.read_bytes() if backup.exists() else None
                    if source_changed() or current_backup != prior:
                        skipped_reason = "备份期间本地存档已变化，已跳过写回。请重新同步。"
                    else:
                        os.replace(staged_backup, backup)
                        if source_changed():
                            skipped_reason = "备份期间本地存档已变化，已跳过写回。请重新同步。"
                        else:
                            os.replace(stage, target_lua)
                            wrote_back = True

    # Limit both staging and commit to this device and the merged file.
    git_pushed = False
    if use_git:
        tracked = (f"snapshots/{local_snap.name}", "merged/ForeverTale.lua")
        _run_git(sync_dir, "add", "--", *tracked)
        status = _run_git(sync_dir, "status", "--porcelain", "--", *tracked)
        if status.stdout.strip():
            stamp = datetime.now().strftime("%Y-%m-%d %H:%M")
            _run_git(sync_dir, "commit", "--only", "-m", f"sync({dev}): ForeverTale multi-PC merge ({stamp})", "--", *tracked)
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
        "rolling_backup": str(rolling_backup_path) if rolling_backup_path else "",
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
    parser.add_argument(
        "--max-backups",
        type=int,
        default=DEFAULT_MAX_ROLLING_BACKUPS,
        help="Maximum rolling timestamped pre-sync backups kept per device (default: 20)",
    )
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
            max_backups=args.max_backups,
        )
    except Exception as exc:  # noqa: BLE001
        print(f"[ForeverTale Sync] 错误：{exc}", file=sys.stderr)
        sys.exit(1)

    print(f"[ForeverTale Sync] 设备：{res['device']} | 已合并 {len(res['sources_merged'])} 份快照 | 共 {res['characters']} 个角色")
    if res["wrote_back"]:
        rb = res.get("rolling_backup")
        extra = f"；滚动冷备：{rb}" if rb else ""
        print(f"[ForeverTale Sync] 已安全写回本机游戏 ForeverTale.lua（原档已备份为 .bak{extra}）")
    elif res["skipped_reason"]:
        print(f"[ForeverTale Sync] 提示：{res['skipped_reason']}")
    if args.git:
        print("[ForeverTale Sync] 私有 Git 仓库同步：" + ("已推送最新快照" if res["git_pushed"] else "无新增变更"))


if __name__ == "__main__":
    main()
