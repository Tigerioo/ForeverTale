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
DEFAULT_MAX_ROLLING_BACKUPS = 20

_ORIGIN_PRIORITY: dict[str, int] = {
    "baseline": 1,
    "equip": 2,
    "loot": 3,
}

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
        "oneLife",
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
        "oneLifeHall",
    }
)

_ONE_LIFE_STATUS_RANK: dict[str, int] = {
    "none": 0,
    "alive": 1,
    "immortal": 2,
    "fallen": 3,
    "fallen_immortal": 4,
}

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
    for snap in _as_dict_by_int(char_data.get("levelSnapshots"), "level").values():
        ts = max(ts, int(snap.get("ts") or 0))
    for loot in _as_dict_by_int(char_data.get("recentLootOrigins")).values():
        ts = max(ts, int(loot.get("at") or 0))
    cs = char_data.get("charSheet")
    if isinstance(cs, dict):
        ts = max(ts, int(cs.get("updatedAt") or 0))
    sp = char_data.get("serverProfile")
    if isinstance(sp, dict):
        ts = max(ts, int(sp.get("updatedAt") or 0))
    arm = char_data.get("armorySnapshot")
    if isinstance(arm, dict):
        ts = max(ts, int(arm.get("updatedAt") or 0))
    return ts


def _latest_db_timestamp(db: dict[str, Any]) -> int:
    ts = 0
    chars = db.get("characters")
    if isinstance(chars, dict):
        for cdata in chars.values():
            if isinstance(cdata, dict):
                ts = max(ts, _latest_char_timestamp(cdata))
    for outfit in _as_list(db.get("savedOutfits")):
        ts = max(ts, int(outfit.get("updatedAt") or outfit.get("createdAt") or 0))
    audit = db.get("auditReport")
    if isinstance(audit, dict):
        ts = max(ts, int(audit.get("auditedAt") or 0))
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
            else:
                merged[k] = _merge_prefer_richer(merged[k], row)
    result = sorted(merged.values(), key=sort_key_fn)
    if renumber_id:
        for idx, row in enumerate(result, start=1):
            if "id" in row:
                row["id"] = idx
    return result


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


def _normalize_snapshot_entry(snap: dict[str, Any], lv: int) -> dict[str, Any]:
    out = copy.deepcopy(snap)
    out["level"] = lv
    slots_map = _as_dict_by_int(out.get("slots"), "slotId")
    normalized_slots: dict[int, dict[str, Any]] = {}
    for sid, srec in sorted(slots_map.items()):
        s_copy = copy.deepcopy(srec)
        s_copy["slotId"] = sid
        normalized_slots[sid] = s_copy
    out["slots"] = normalized_slots
    if "slotCount" not in out or int(out.get("slotCount") or 0) == 0:
        out["slotCount"] = len(normalized_slots)
    qc = out.get("qualityCounts")
    if isinstance(qc, dict):
        norm_qc: dict[int, int] = {}
        for qk, qv in qc.items():
            try:
                norm_qc[int(qk)] = int(qv or 0)
            except (ValueError, TypeError):
                pass
        out["qualityCounts"] = norm_qc
    return out


def _snapshot_rank(snap: dict[str, Any]) -> tuple[int, int, int, int]:
    is_live = 1 if snap.get("source") == "live" else 0
    slot_count = int(snap.get("slotCount") or len(snap.get("slots") or {}))
    has_slots = 1 if slot_count > 0 else 0
    ts = int(snap.get("ts") or 0)
    return (is_live, has_slots, ts, slot_count)


def _merge_level_snapshots(ordered: list[dict[str, Any]]) -> dict[int, dict[str, Any]]:
    merged: dict[int, dict[str, Any]] = {}
    for b in ordered:
        snaps = _as_dict_by_int(b.get("levelSnapshots"), "level")
        for lv, raw_snap in snaps.items():
            if lv <= 0:
                continue
            cand = _normalize_snapshot_entry(raw_snap, lv)
            cur = merged.get(lv)
            if not cur:
                merged[lv] = cand
            else:
                if _snapshot_rank(cand) >= _snapshot_rank(cur):
                    winner, loser = copy.deepcopy(cand), cur
                else:
                    winner, loser = copy.deepcopy(cur), cand
                # Fill any empty metadata/slots from the other snapshot if winner lacked them
                for meta_k in ("zone", "playedSec", "goldCopper", "avgIlvl", "maxHp", "maxPower", "reason"):
                    if _is_empty_value(winner.get(meta_k)) or winner.get(meta_k) == 0:
                        if not _is_empty_value(loser.get(meta_k)) and loser.get(meta_k) != 0:
                            winner[meta_k] = copy.deepcopy(loser[meta_k])
                merged[lv] = winner
    return {lv: merged[lv] for lv in sorted(merged.keys())}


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


def _resolve_one_life_status(statuses: list[str], has_immortal: bool, has_fallen: bool) -> str:
    if "fallen_immortal" in statuses or (has_immortal and has_fallen):
        return "fallen_immortal"
    best = "none"
    best_rank = 0
    for st in statuses:
        rk = _ONE_LIFE_STATUS_RANK.get(st, 0)
        if rk > best_rank:
            best_rank = rk
            best = st
    return best


def _merge_one_life_violations(lists: list[Any]) -> list[dict[str, Any]]:
    by_affix: dict[str, dict[str, Any]] = {}
    for raw in lists:
        for item in _as_list(raw):
            affix = str(item.get("affix") or "")
            if not affix:
                continue
            prev = by_affix.get(affix)
            if prev is None or int(item.get("at") or 0) < int(prev.get("at") or 0):
                by_affix[affix] = copy.deepcopy(item)
    return sorted(by_affix.values(), key=lambda x: (int(x.get("at") or 0), str(x.get("affix") or "")))


def _merge_one_life_close_calls(lists: list[Any]) -> list[dict[str, Any]]:
    by_key: dict[tuple[int, int, float], dict[str, Any]] = {}
    for raw in lists:
        for item in _as_list(raw):
            at = int(item.get("at") or 0)
            lv = int(item.get("level") or 0)
            hp = round(float(item.get("minHpPct") or 0.0), 1)
            key = (at, lv, hp)
            prev = by_key.get(key)
            if prev is None:
                by_key[key] = copy.deepcopy(item)
            else:
                by_key[key] = _merge_prefer_richer(prev, item)
    merged = sorted(by_key.values(), key=lambda x: (int(x.get("at") or 0), int(x.get("level") or 0)))
    for idx, rec in enumerate(merged, start=1):
        rec["id"] = idx
    return merged


def _merge_one_life_death_info(infos: list[dict[str, Any]]) -> dict[str, Any] | None:
    valid = [d for d in infos if isinstance(d, dict) and d]
    if not valid:
        return None
    merged = copy.deepcopy(valid[0])
    for nxt in valid[1:]:
        prev_ep = str(merged.get("epitaph") or "")
        nxt_ep = str(nxt.get("epitaph") or "")
        merged = _merge_prefer_richer(merged, nxt)
        if nxt_ep:
            merged["epitaph"] = nxt_ep
        elif prev_ep:
            merged["epitaph"] = prev_ep
        # Prefer earliest authentic death timestamp
        t1, t2 = int(merged.get("at") or 0), int(nxt.get("at") or 0)
        if t1 > 0 and t2 > 0:
            merged["at"] = min(t1, t2)
    return merged


def _merge_one_life(ordered: list[dict[str, Any]]) -> dict[str, Any] | None:
    ols = [b.get("oneLife") for b in ordered if isinstance(b.get("oneLife"), dict) and b.get("oneLife")]
    if not ols:
        return None

    enabled = any(bool(o.get("enabled")) for o in ols)
    statuses = [str(o.get("status") or "none") for o in ols]
    has_immortal = any(o.get("status") in ("immortal", "fallen_immortal") or o.get("immortalAt") for o in ols)
    has_fallen = any(o.get("status") in ("fallen", "fallen_immortal") or isinstance(o.get("fallen"), dict) for o in ols)
    final_status = _resolve_one_life_status(statuses, has_immortal, has_fallen)

    base = copy.deepcopy(ols[-1])
    for o in ols:
        base = _merge_prefer_richer(base, o)

    enrolled_times = [int(o.get("enrolledAt") or 0) for o in ols if int(o.get("enrolledAt") or 0) > 0]
    enrolled_levels = [int(o.get("enrolledLevel") or 0) for o in ols if int(o.get("enrolledLevel") or 0) > 0]
    immortal_times = [int(o.get("immortalAt") or 0) for o in ols if int(o.get("immortalAt") or 0) > 0]
    immortal_played = [int(o.get("immortalPlayedSec") or 0) for o in ols if int(o.get("immortalPlayedSec") or 0) > 0]

    # Merge affixes (once enabled on any device, keep enabled so vows stay truthful)
    merged_affixes: dict[str, Any] = {"noAH": False, "noTrade": False, "noMail": False, "soloMode": "off"}
    solo_rank = {"off": 0, "dungeon_only": 1, "strict_solo": 2}
    for o in ols:
        af = o.get("affixes")
        if isinstance(af, dict):
            for k in ("noAH", "noTrade", "noMail"):
                if af.get(k):
                    merged_affixes[k] = True
            sm = str(af.get("soloMode") or "off")
            if solo_rank.get(sm, 0) > solo_rank.get(str(merged_affixes["soloMode"]), 0):
                merged_affixes["soloMode"] = sm

    # Merge 10-level milestones by level int key
    merged_milestones: dict[int, dict[str, Any]] = {}
    for o in ols:
        ms = o.get("milestones")
        if isinstance(ms, dict):
            for mk, mv in ms.items():
                if not isinstance(mv, dict):
                    continue
                try:
                    lv_key = int(mk)
                except (TypeError, ValueError):
                    continue
                prev = merged_milestones.get(lv_key)
                if prev is None or int(mv.get("at") or 0) < int(prev.get("at") or 0):
                    merged_milestones[lv_key] = copy.deepcopy(mv)

    base["enabled"] = enabled
    base["status"] = final_status
    base["generation"] = max(int(o.get("generation") or 1) for o in ols)
    base["enrolledAt"] = min(enrolled_times) if enrolled_times else 0
    base["enrolledLevel"] = min(enrolled_levels) if enrolled_levels else 1
    base["trackedSecSinceEnroll"] = max(int(o.get("trackedSecSinceEnroll") or 0) for o in ols)
    base["serverVerifiedAt"] = max(int(o.get("serverVerifiedAt") or 0) for o in ols)
    base["affixes"] = merged_affixes
    base["affixViolations"] = _merge_one_life_violations([o.get("affixViolations") for o in ols])
    base["closeCalls"] = _merge_one_life_close_calls([o.get("closeCalls") for o in ols])
    base["milestones"] = merged_milestones
    if immortal_times:
        base["immortalAt"] = min(immortal_times)
    if immortal_played:
        base["immortalPlayedSec"] = min(immortal_played)
    fallen_merged = _merge_one_life_death_info([o.get("fallen") for o in ols if isinstance(o.get("fallen"), dict)])
    if fallen_merged is not None:
        base["fallen"] = fallen_merged
    elif "fallen" in base:
        del base["fallen"]
    return base


def _merge_one_life_hall(ordered_dbs: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    grouped: dict[str, list[dict[str, Any]]] = {}
    for d in ordered_dbs:
        hall = d.get("oneLifeHall")
        if isinstance(hall, dict):
            for guid, entry in hall.items():
                if isinstance(entry, dict) and entry:
                    grouped.setdefault(str(guid), []).append(entry)

    result: dict[str, dict[str, Any]] = {}
    for guid, entries in grouped.items():
        merged = copy.deepcopy(entries[-1])
        for e in entries:
            merged = _merge_prefer_richer(merged, e)
        statuses = [str(e.get("status") or "none") for e in entries]
        has_imm = any(e.get("status") in ("immortal", "fallen_immortal") for e in entries)
        has_fal = any(e.get("status") in ("fallen", "fallen_immortal") or isinstance(e.get("deathInfo"), dict) for e in entries)
        merged["charGuid"] = guid
        merged["status"] = _resolve_one_life_status(statuses, has_imm, has_fal)
        merged["generation"] = max(int(e.get("generation") or 1) for e in entries)
        merged["maxLevel"] = max(int(e.get("maxLevel") or 1) for e in entries)
        merged["survivedPlayedSec"] = max(int(e.get("survivedPlayedSec") or 0) for e in entries)
        merged["kills"] = max(int(e.get("kills") or 0) for e in entries)
        merged["quests"] = max(int(e.get("quests") or 0) for e in entries)
        merged["affixViolations"] = _merge_one_life_violations([e.get("affixViolations") for e in entries])
        merged_cc = _merge_one_life_close_calls([e.get("closeCalls") for e in entries])
        if merged_cc:
            merged["closeCalls"] = merged_cc
        merged["closeCallCount"] = max(max(int(e.get("closeCallCount") or 0) for e in entries), len(merged_cc))
        death_merged = _merge_one_life_death_info([e.get("deathInfo") for e in entries if isinstance(e.get("deathInfo"), dict)])
        if death_merged is not None:
            merged["deathInfo"] = death_merged
        # Pick richest finalGearSnapshot
        best_snap = None
        best_rank = (-1, -1, -1, -1)
        for e in entries:
            sn = e.get("finalGearSnapshot")
            if isinstance(sn, dict) and sn:
                norm = _normalize_snapshot_entry(sn, int(sn.get("level") or merged["maxLevel"]))
                rk = _snapshot_rank(norm)
                if rk >= best_rank:
                    best_rank = rk
                    best_snap = norm
        if best_snap is not None:
            merged["finalGearSnapshot"] = best_snap
        result[guid] = merged
    return result


def _merge_character(bundles: list[dict[str, Any]]) -> dict[str, Any]:
    # Sort bundles oldest -> newest so latest metadata/money naturally wins
    ordered = sorted(bundles, key=_latest_char_timestamp)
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
        conflict_resolver=lambda a, b: (
            _merge_prefer_richer(a, b)
            if int(b.get("levelPlayedSec") or 0) >= int(a.get("levelPlayedSec") or 0)
            else _merge_prefer_richer(b, a)
        ),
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
            **_merge_prefer_richer(a, b),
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

    # 4. Party companions (v1.3.0 / v1.4.0 deep merge: runs, bosses, notes, reunion metadata)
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
                    party_time[name] = cloned
                else:
                    merged_ally = _merge_prefer_richer(cur, rec)
                    merged_ally["seconds"] = max(int(cur.get("seconds") or 0), int(rec.get("seconds") or 0))
                    first_candidates = [
                        int(x.get("firstSeen") or 0)
                        for x in (cur, rec)
                        if int(x.get("firstSeen") or 0) > 0
                    ]
                    if first_candidates:
                        merged_ally["firstSeen"] = min(first_candidates)
                    cur_seen = int(cur.get("lastSeen") or 0)
                    rec_seen = int(rec.get("lastSeen") or 0)
                    merged_ally["lastSeen"] = max(cur_seen, rec_seen)
                    if "lastAt" in cur or "lastAt" in rec:
                        merged_ally["lastAt"] = max(int(cur.get("lastAt") or 0), int(rec.get("lastAt") or 0))
                    if "level" in cur or "level" in rec:
                        merged_ally["level"] = max(int(cur.get("level") or 0), int(rec.get("level") or 0))

                    # Update descriptive identity fields from newer sighting
                    if rec_seen >= cur_seen:
                        for fld in ("name", "guid", "className", "classToken", "guild", "lastZone"):
                            if rec.get(fld):
                                merged_ally[fld] = rec[fld]
                    else:
                        for fld in ("name", "guid", "className", "classToken", "guild", "lastZone"):
                            if not merged_ally.get(fld) and rec.get(fld):
                                merged_ally[fld] = rec[fld]

                    # Latest non-empty note wins
                    if rec.get("note"):
                        merged_ally["note"] = rec["note"]

                    # Merge dungeon run history + monotonic run/boss counters
                    if "runs" in cur or "runs" in rec:
                        runs = _merge_party_runs(cur.get("runs"), rec.get("runs"))
                        merged_ally["runs"] = runs
                        merged_ally["dungeonRuns"] = max(
                            int(cur.get("dungeonRuns") or 0),
                            int(rec.get("dungeonRuns") or 0),
                            len(runs),
                        )
                        merged_ally["bossKillsTogether"] = max(
                            int(cur.get("bossKillsTogether") or 0),
                            int(rec.get("bossKillsTogether") or 0),
                            sum(int(r.get("bosses") or 0) for r in runs),
                        )
                    else:
                        if "dungeonRuns" in cur or "dungeonRuns" in rec:
                            merged_ally["dungeonRuns"] = max(
                                int(cur.get("dungeonRuns") or 0),
                                int(rec.get("dungeonRuns") or 0),
                            )
                        if "bossKillsTogether" in cur or "bossKillsTogether" in rec:
                            merged_ally["bossKillsTogether"] = max(
                                int(cur.get("bossKillsTogether") or 0),
                                int(rec.get("bossKillsTogether") or 0),
                            )

                    cur_dat = int(cur.get("lastDungeonAt") or 0)
                    rec_dat = int(rec.get("lastDungeonAt") or 0)
                    if rec_dat > 0 and rec_dat >= cur_dat:
                        merged_ally["lastDungeonAt"] = rec_dat
                        if rec.get("lastDungeon"):
                            merged_ally["lastDungeon"] = rec["lastDungeon"]
                        if rec.get("lastDungeonKind"):
                            merged_ally["lastDungeonKind"] = rec["lastDungeonKind"]
                    party_time[name] = merged_ally

    # 5. Legacy snapshot (monotonic progress per achievementId + preserve newer metadata fields)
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
                merged_lc = _merge_prefer_richer(cur, lc)
                # Newer boolean/points metadata (isZoneExplore, isLegacyPoint, points) must survive
                for meta_k in ("isZoneExplore", "isLegacyPoint", "points", "zoneKey", "catName", "isExplore"):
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
                merged_lc["pct"] = 100 if done else max(int(cur.get("pct") or 0), int(lc.get("pct") or 0))
                if done:
                    merged_lc["missing"] = []
                elif int(lc.get("cur") or 0) >= int(cur.get("cur") or 0) and lc.get("missing") is not None:
                    merged_lc["missing"] = copy.deepcopy(lc.get("missing"))
                if "doneNames" in cur or "doneNames" in lc:
                    done_names = _as_str_list(cur.get("doneNames"))
                    for dn in _as_str_list(lc.get("doneNames")):
                        if dn not in done_names:
                            done_names.append(dn)
                    merged_lc["doneNames"] = done_names
                if lc.get("earnedDate"):
                    merged_lc["earnedDate"] = lc["earnedDate"]
                legacy_map[aid] = merged_lc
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
                    merged_cat = _merge_prefer_richer(cur, cat)
                    col = max(int(cur.get("collected") or 0), int(cat.get("collected") or 0))
                    tot = max(int(cur.get("total") or 0), int(cat.get("total") or 0))
                    merged_cat["collected"] = col
                    merged_cat["total"] = tot
                    merged_cat["pct"] = int(round((col / tot) * 100)) if tot > 0 else 0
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

    # 7. Gear catalog (per itemId lifetime, level span & originType reconciliation)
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
                    merged_g = _merge_prefer_richer(cur, rec)
                    merged_g["equippedSec"] = max(int(cur.get("equippedSec") or 0), int(rec.get("equippedSec") or 0))
                    merged_g["killsWith"] = max(int(cur.get("killsWith") or 0), int(rec.get("killsWith") or 0))
                    merged_g["minLevel"] = min(int(cur.get("minLevel") or 999), int(rec.get("minLevel") or 999))
                    merged_g["maxLevel"] = max(int(cur.get("maxLevel") or 0), int(rec.get("maxLevel") or 0))
                    first_lv_vals = [
                        int(x.get("firstLevel") or 0)
                        for x in (cur, rec)
                        if int(x.get("firstLevel") or 0) > 0
                    ]
                    if first_lv_vals:
                        merged_g["firstLevel"] = min(first_lv_vals)
                    if "itemLevel" in cur or "itemLevel" in rec:
                        merged_g["itemLevel"] = max(int(cur.get("itemLevel") or 0), int(rec.get("itemLevel") or 0))
                    merged_g["firstSeenAt"] = min(
                        int(cur.get("firstSeenAt") or 10**12),
                        int(rec.get("firstSeenAt") or 10**12),
                    )
                    merged_g["lastSeenAt"] = max(int(cur.get("lastSeenAt") or 0), int(rec.get("lastSeenAt") or 0))
                    if rec.get("link"):
                        merged_g["link"] = rec["link"]
                    # Reconcile originType by specificity: loot > equip > baseline
                    cur_ot = str(cur.get("originType") or "")
                    rec_ot = str(rec.get("originType") or "")
                    if _ORIGIN_PRIORITY.get(rec_ot, 0) > _ORIGIN_PRIORITY.get(cur_ot, 0):
                        merged_g["originType"] = rec_ot
                        if rec.get("originZone"):
                            merged_g["originZone"] = rec["originZone"]
                    elif cur_ot:
                        merged_g["originType"] = cur_ot
                    gear_catalog[iid] = merged_g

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

    if sp_updated > 0 or sp_quests > 0 or sp_reps or sp_profs or sp_bosses or sp_extra:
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
            "statistics": [sp_stats[k] for k in sorted(sp_stats.keys())],
            "statMap": sp_stat_map,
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
                merged_r = _merge_prefer_richer(cur, rec)
                merged_r["kills"] = max(int(cur.get("kills") or 0), int(rec.get("kills") or 0))
                merged_r["deaths"] = max(int(cur.get("deaths") or 0), int(rec.get("deaths") or 0))
                merged_r["firstSeenAt"] = min(
                    int(cur.get("firstSeenAt") or 10**12),
                    int(rec.get("firstSeenAt") or 10**12),
                )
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
            cand_eq = _as_str_list(b.get("equippedStamps"))
            if cand_eq or equipped_stamps is None:
                equipped_stamps = cand_eq[:3]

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
    for mono_sum_key in ("legacyPointsTotal", "legacyPointsCompleted", "zoneExploreTotal", "zoneExploreCompleted"):
        if any(mono_sum_key in (b.get("summary") or {}) for b in ordered):
            summary[mono_sum_key] = max(int((b.get("summary") or {}).get(mono_sum_key) or 0) for b in ordered)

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
    one_life_merged = _merge_one_life(ordered)
    if one_life_merged is not None:
        result["oneLife"] = one_life_merged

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
        return {"schemaVersion": 7, "addonVersion": "1.5.0", "settings": {}, "characters": {}}

    # Sort oldest -> newest so latest device settings & addonVersion win deterministically
    ordered_dbs = sorted(valid, key=_latest_db_timestamp)

    merged_settings: dict[str, Any] = {}
    max_schema = 5
    addon_ver = "1.5.0"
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
    one_life_hall = _merge_one_life_hall(ordered_dbs)
    if one_life_hall or any("oneLifeHall" in d for d in ordered_dbs):
        result["oneLifeHall"] = one_life_hall
    if latest_audit is not None:
        result["auditReport"] = latest_audit
    for rk, rv in extra_root.items():
        result[rk] = rv

    return result


def load_db_from_lua_file(path: Path) -> dict[str, Any] | None:
    raw = path.read_text(encoding="utf-8", errors="ignore")
    parsed = parse_saved_variables(raw)
    root = parsed.get("ForeverTaleDB") or parsed.get("AzerothChronicleDB")
    return root if isinstance(root, dict) else None


# ============================================================================
# 3. WoW Running Safety Check, Rolling Backups & Private Git Sync Orchestrator
# ============================================================================


def is_wow_running() -> bool:
    """Return True if World of Warcraft appears to be running (prevents clobbered write-back)."""
    system = platform.system().lower()
    try:
        if system == "darwin":
            res = subprocess.run(["pgrep", "-if", "World of Warcraft"], capture_output=True, text=True)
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
    lua_path: Path,
    backup_root: Path,
    device_name: str,
    max_keep: int = DEFAULT_MAX_ROLLING_BACKUPS,
) -> Path:
    """Save a timestamped pre-write-back backup copy and retain the latest max_keep copies."""
    dev_dir = backup_root / device_name
    dev_dir.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    dest = dev_dir / f"ForeverTale-{stamp}.lua"
    seq = 1
    while dest.exists():
        dest = dev_dir / f"ForeverTale-{stamp}-{seq:02d}.lua"
        seq += 1
    shutil.copy2(lua_path, dest)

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

    # 4. Write merged master back to local WoW SavedVariables (with rolling backup + running check)
    wrote_back = False
    skipped_reason = ""
    rolling_backup_path: Path | None = None
    if write_back:
        if is_wow_running() and not force_while_running:
            skipped_reason = "检测到魔兽世界正在运行，已跳过写回本地 WTF（合并总档已保存，退出游戏后再运行一次即可安全写回）。"
        else:
            rolling_backup_path = _save_rolling_backup(lua_path, backup_dir, dev, max_keep=max_backups)
            backup = lua_path.with_suffix(".lua.bak")
            shutil.copy2(lua_path, backup)
            target_lua = lua_path.with_name("ForeverTale.lua")
            tmp_target = target_lua.with_suffix(".lua.tmp")
            tmp_target.write_text(rendered_lua, encoding="utf-8")
            os.replace(tmp_target, target_lua)
            wrote_back = True

    # 5. Update local SQLite DB from merged master
    sqlite_summary = sync_lua_file(merged_master, db_path)

    # 6. Commit & push to private Git repo (only snapshots/ and merged/, never local backups/)
    git_pushed = False
    if use_git:
        _run_git(sync_dir, "add", "snapshots", "merged")
        status = _run_git(sync_dir, "status", "--porcelain", "--", "snapshots", "merged")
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
