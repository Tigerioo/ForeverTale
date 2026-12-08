#!/usr/bin/env python3
"""Reproducible Blizzard DB2 Coordinate & Canvas Audit Tool for ForeverTale.

Validates:
  1. addon/ForeverTale/Systems/Navigator.lua (EXPLORE_LANDMARKS_RAW) against Blizzard DB2 CSVs
     (Achievement + CriteriaTree + Criteria(Type=43) + WorldMapOverlay + UiMapAssignment):
     - Reports missing criteria, stale/extra landmarks, EN label mismatches, and coordinate drift >= threshold.
  2. Eastern Plaguelands (UiMapID 1423) & shifted-canvas accuracy:
     - Compares Classic Era vs WoW Forever (1.60.1+) UiMapAssignment bounds to detect expanded canvases,
       and verifies EPL Navigator landmarks and RoadGraph nodes/bounds align to the expanded canvas.
  3. addon/ForeverTale/Systems/RoadGraph.lua:
     - Validates FALLBACK_ZONE_BOUNDS against UiMapAssignment world-yard bounds,
       RAW_NODES map/range integrity, and RAW_EDGES endpoint integrity.

Usage:
  # Audit against local DB2 CSV cache:
  python3 scripts/sync_db2_coords.py --db2-dir /path/to/db2 --strict

  # Fetch fresh DB2 CSVs from wago.tools for a future WoW Forever build (e.g. 1.60.2) and audit:
  python3 scripts/sync_db2_coords.py --fetch --build 1.60.2.xxxxx --db2-dir /tmp/db2_1602 --strict
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

DEFAULT_FOREVER_BUILD = "1.60.1.70450"
DEFAULT_CLASSIC_BUILD = "1.15.8.64761"
WAGO_DB2_URL = "https://wago.tools/db2/{table}/csv"

# Standard WoW WorldMapOverlay art layer pixel dimensions (UiMapArtStyleLayer LayerWidth x LayerHeight)
MAP_LAYER_WIDTH = 1002.0
MAP_LAYER_HEIGHT = 668.0

# Known Classic-art zones whose UiMapAssignment canvas expanded in WoW Forever 1.60.1+ while
# WorldMapOverlay HitRects stayed authored in Classic Era pixel space.
REPROJECT_CLASSIC_TO_FOREVER_MAPS = frozenset({1423})

# Required DB2 CSV tables (filename -> (wago_table, locale, build_kind))
DB2_TABLES: dict[str, tuple[str, str, str]] = {
    "Achievement_zhCN.csv": ("Achievement", "zhCN", "forever"),
    "Achievement_enUS.csv": ("Achievement", "enUS", "forever"),
    "CriteriaTree_zhCN.csv": ("CriteriaTree", "zhCN", "forever"),
    "CriteriaTree_enUS.csv": ("CriteriaTree", "enUS", "forever"),
    "Criteria_zhCN.csv": ("Criteria", "zhCN", "forever"),
    "AreaTable_zhCN.csv": ("AreaTable", "zhCN", "forever"),
    "AreaTable_enUS.csv": ("AreaTable", "enUS", "forever"),
    "UiMap_zhCN.csv": ("UiMap", "zhCN", "forever"),
    "UiMap_enUS.csv": ("UiMap", "enUS", "forever"),
    "UiMapXMapArt_zhCN.csv": ("UiMapXMapArt", "zhCN", "forever"),
    "UiMapAssignment_zhCN.csv": ("UiMapAssignment", "zhCN", "forever"),
    "WorldMapOverlay_zhCN.csv": ("WorldMapOverlay", "zhCN", "forever"),
    "AreaPOI_zhCN.csv": ("AreaPOI", "zhCN", "forever"),
    "UiMapAssignment_classic.csv": ("UiMapAssignment", "enUS", "classic"),
}

# EPL anchor points used to verify RoadGraph.lua aligns with the expanded 1.60.1 canvas
EPL_ROAD_ANCHORS: dict[str, str] = {
    "ek_epl_marris": "玛瑞斯农场",
    "ek_epl_crown": "皇冠哨塔",
    "ek_epl_darrow": "达隆郡",
    "ek_epl_corin": "考林路口",
    "ek_epl_lhc": "圣光之愿礼拜堂",
    "ek_epl_tyr": "提尔之手",
    "ek_epl_eastwall": "东墙哨塔",
    "ek_epl_northpass": "北地哨塔",
    "ek_epl_strat": "斯坦索姆",
}


def _repo_root() -> Path:
    return Path(__file__).resolve().parent.parent


def _load_csv(path: Path) -> list[dict[str, str]]:
    with path.open("r", newline="", encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def fetch_db2_tables(
    db2_dir: Path,
    forever_build: str = DEFAULT_FOREVER_BUILD,
    classic_build: str = DEFAULT_CLASSIC_BUILD,
    force: bool = False,
    timeout: float = 30.0,
) -> list[str]:
    """Download required Blizzard DB2 CSV tables from wago.tools into db2_dir."""
    db2_dir.mkdir(parents=True, exist_ok=True)
    fetched: list[str] = []
    for filename, (table, locale, kind) in DB2_TABLES.items():
        dest = db2_dir / filename
        if dest.exists() and dest.stat().st_size > 64 and not force:
            continue
        build = forever_build if kind == "forever" else classic_build
        params = urllib.parse.urlencode({"build": build, "locale": locale})
        url = f"{WAGO_DB2_URL.format(table=table)}?{params}"
        req = urllib.request.Request(url, headers={"User-Agent": "ForeverTale-DB2-Audit/1.0"})
        try:
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                data = resp.read()
        except urllib.error.URLError as exc:
            raise RuntimeError(f"Failed to fetch {filename} from {url}: {exc}") from exc
        if data.lstrip().startswith(b"{"):
            raise RuntimeError(f"wago.tools returned error JSON for {filename} ({url}): {data[:200]!r}")
        dest.write_bytes(data)
        fetched.append(filename)
    return fetched


def _extract_lua_block(text: str, marker: str) -> str:
    start = text.find(marker)
    if start == -1:
        raise ValueError(f"Could not locate {marker!r} in Lua file")
    end = text.find("\n}\n", start)
    if end == -1:
        end = text.rfind("\n}")
    if end == -1:
        raise ValueError(f"Could not locate closing brace for {marker!r}")
    return text[start : end + 3]


def parse_navigator_landmarks(nav_path: Path) -> dict[int, list[dict[str, Any]]]:
    """Parse EXPLORE_LANDMARKS_RAW from addon/ForeverTale/Systems/Navigator.lua."""
    text = nav_path.read_text(encoding="utf-8")
    block = _extract_lua_block(text, "local EXPLORE_LANDMARKS_RAW = {")
    zones: dict[int, list[dict[str, Any]]] = {}
    cur_mid: int | None = None
    entry_re = re.compile(r'\{\s*"([^"]+)",\s*"([^"]+)",\s*([-\d.]+),\s*([-\d.]+)\s*\}')
    zone_re = re.compile(r"^\s*\[(\d+)\]\s*=\s*\{")
    for line in block.splitlines():
        zm = zone_re.match(line)
        if zm:
            cur_mid = int(zm.group(1))
            zones[cur_mid] = []
        elif cur_mid is not None:
            for em in entry_re.finditer(line):
                zones[cur_mid].append(
                    {
                        "zh": em.group(1),
                        "en": em.group(2),
                        "x": float(em.group(3)),
                        "y": float(em.group(4)),
                    }
                )
    return zones


def parse_roadgraph(rg_path: Path) -> tuple[dict[int, dict[str, Any]], list[dict[str, Any]], list[tuple[str, str]]]:
    """Parse FALLBACK_ZONE_BOUNDS, RAW_NODES, and RAW_EDGES from RoadGraph.lua."""
    text = rg_path.read_text(encoding="utf-8")

    # 1. FALLBACK_ZONE_BOUNDS
    bounds_block = _extract_lua_block(text, "local FALLBACK_ZONE_BOUNDS = {")
    bounds: dict[int, dict[str, Any]] = {}
    b_re = re.compile(
        r"\[(\d+)\]\s*=\s*\{\s*inst\s*=\s*(\d+),\s*top\s*=\s*([-\d.]+),\s*"
        r"bottom\s*=\s*([-\d.]+),\s*left\s*=\s*([-\d.]+),\s*right\s*=\s*([-\d.]+)\s*\}"
    )
    for m in b_re.finditer(bounds_block):
        bounds[int(m.group(1))] = {
            "inst": int(m.group(2)),
            "top": float(m.group(3)),
            "bottom": float(m.group(4)),
            "left": float(m.group(5)),
            "right": float(m.group(6)),
        }

    # 2. RAW_NODES
    nodes_block = _extract_lua_block(text, "local RAW_NODES = {")
    nodes: list[dict[str, Any]] = []
    n_re = re.compile(r'\{\s*"([^"]+)",\s*(\d+),\s*([-\d.]+),\s*([-\d.]+),\s*"([^"]+)"')
    for m in n_re.finditer(nodes_block):
        nodes.append(
            {
                "id": m.group(1),
                "mapId": int(m.group(2)),
                "x": float(m.group(3)),
                "y": float(m.group(4)),
                "name": m.group(5),
            }
        )

    # 3. RAW_EDGES
    edges_block = _extract_lua_block(text, "local RAW_EDGES = {")
    edges: list[tuple[str, str]] = []
    e_re = re.compile(r'\{\s*"([^"]+)",\s*"([^"]+)"')
    for m in e_re.finditer(edges_block):
        edges.append((m.group(1), m.group(2)))

    return bounds, nodes, edges


def _load_uimap_bounds(path: Path) -> dict[int, dict[str, Any]]:
    out: dict[int, dict[str, Any]] = {}
    for r in _load_csv(path):
        if r.get("OrderIndex", "0") != "0":
            continue
        mid = int(r["UiMapID"])
        out[mid] = {
            "inst": int(r["MapID"]),
            "bottom": float(r["Region_0"]),
            "right": float(r["Region_1"]),
            "top": float(r["Region_3"]),
            "left": float(r["Region_4"]),
            "area_id": int(r.get("AreaID") or 0),
        }
    return out


def _overlay_center_pct(overlay: dict[str, str]) -> tuple[float, float]:
    hl = int(overlay["HitRectLeft"])
    hr = int(overlay["HitRectRight"])
    ht = int(overlay["HitRectTop"])
    hb = int(overlay["HitRectBottom"])
    if hr > hl and hb > ht:
        x = (hl + hr) / 2.0 / MAP_LAYER_WIDTH * 100.0
        y = (ht + hb) / 2.0 / MAP_LAYER_HEIGHT * 100.0
    else:
        x = (int(overlay["OffsetX"]) + int(overlay["TextureWidth"]) / 2.0) / MAP_LAYER_WIDTH * 100.0
        y = (int(overlay["OffsetY"]) + int(overlay["TextureHeight"]) / 2.0) / MAP_LAYER_HEIGHT * 100.0
    return x, y


def _reproject_pct(
    x_pct: float,
    y_pct: float,
    src_bounds: dict[str, Any],
    dst_bounds: dict[str, Any],
) -> tuple[float, float]:
    wx = src_bounds["top"] + (src_bounds["bottom"] - src_bounds["top"]) * (y_pct / 100.0)
    wy = src_bounds["left"] + (src_bounds["right"] - src_bounds["left"]) * (x_pct / 100.0)
    nx = (wy - dst_bounds["left"]) / (dst_bounds["right"] - dst_bounds["left"]) * 100.0
    ny = (wx - dst_bounds["top"]) / (dst_bounds["bottom"] - dst_bounds["top"]) * 100.0
    return nx, ny


def run_audit(
    db2_dir: Path,
    nav_path: Path,
    rg_path: Path,
    drift_threshold: float = 5.0,
    bounds_threshold: float = 1.0,
) -> dict[str, Any]:
    """Run full Blizzard DB2 coordinate & canvas audit on Navigator.lua and RoadGraph.lua."""
    required = [
        "Achievement_zhCN.csv",
        "CriteriaTree_zhCN.csv",
        "Criteria_zhCN.csv",
        "AreaTable_zhCN.csv",
        "UiMap_zhCN.csv",
        "UiMapXMapArt_zhCN.csv",
        "UiMapAssignment_zhCN.csv",
        "WorldMapOverlay_zhCN.csv",
    ]
    missing_csv = [fn for fn in required if not (db2_dir / fn).exists()]
    if missing_csv:
        raise FileNotFoundError(
            f"Missing required DB2 CSVs in {db2_dir}: {', '.join(missing_csv)}. "
            "Pass --fetch to download them from wago.tools or specify --db2-dir."
        )

    ach_zh = _load_csv(db2_dir / "Achievement_zhCN.csv")
    ct_zh = _load_csv(db2_dir / "CriteriaTree_zhCN.csv")
    ct_en_path = db2_dir / "CriteriaTree_enUS.csv"
    ct_en = {int(r["ID"]): r["Description_lang"] for r in _load_csv(ct_en_path)} if ct_en_path.exists() else {}
    crit = {int(r["ID"]): r for r in _load_csv(db2_dir / "Criteria_zhCN.csv")}
    area_zh = {int(r["ID"]): r for r in _load_csv(db2_dir / "AreaTable_zhCN.csv")}
    uimap_zh = {int(r["ID"]): r["Name_lang"] for r in _load_csv(db2_dir / "UiMap_zhCN.csv")}
    uimap_en_path = db2_dir / "UiMap_enUS.csv"
    uimap_en = {int(r["ID"]): r["Name_lang"] for r in _load_csv(uimap_en_path)} if uimap_en_path.exists() else {}
    uimap_by_zh = {r["Name_lang"]: int(r["ID"]) for r in _load_csv(db2_dir / "UiMap_zhCN.csv") if r.get("Type") == "3"}

    b_for = _load_uimap_bounds(db2_dir / "UiMapAssignment_zhCN.csv")
    classic_path = db2_dir / "UiMapAssignment_classic.csv"
    b_cls = _load_uimap_bounds(classic_path) if classic_path.exists() else {}

    area_to_uimap = {v["area_id"]: mid for mid, v in b_for.items() if v["area_id"] > 0}
    xart = {
        int(r["UiMapID"]): int(r["UiMapArtID"])
        for r in _load_csv(db2_dir / "UiMapXMapArt_zhCN.csv")
        if r.get("PhaseID", "0") == "0"
    }
    art_to_uimap = {art: mid for mid, art in xart.items()}
    wmo_by_id = {int(r["ID"]): r for r in _load_csv(db2_dir / "WorldMapOverlay_zhCN.csv")}

    ct_children: dict[int, list[dict[str, str]]] = {}
    for r in ct_zh:
        p = int(r["Parent"])
        if p > 0:
            ct_children.setdefault(p, []).append(r)

    # ------------------------------------------------------------------
    # 1. Detect shifted/expanded canvases (Classic vs Forever)
    # ------------------------------------------------------------------
    canvas_shifts: list[dict[str, Any]] = []
    for mid in sorted(set(b_cls.keys()) & set(b_for.keys())):
        c, f = b_cls[mid], b_for[mid]
        max_yd = max(abs(c[k] - f[k]) for k in ("top", "bottom", "left", "right"))
        if max_yd > 1.0:
            canvas_shifts.append(
                {
                    "mapId": mid,
                    "zone": uimap_zh.get(mid, str(mid)),
                    "zoneEn": uimap_en.get(mid, ""),
                    "maxYardShift": round(max_yd, 2),
                    "classicBounds": {k: round(c[k], 1) for k in ("top", "bottom", "left", "right")},
                    "foreverBounds": {k: round(f[k], 1) for k in ("top", "bottom", "left", "right")},
                }
            )

    # ------------------------------------------------------------------
    # 2. Extract canonical DB2 exploration criteria & audit Navigator.lua
    # ------------------------------------------------------------------
    nav_zones = parse_navigator_landmarks(nav_path)
    db2_zones: dict[int, list[dict[str, Any]]] = {}
    missing_criteria: list[dict[str, Any]] = []
    extra_landmarks: list[dict[str, Any]] = []
    en_mismatches: list[dict[str, Any]] = []
    coord_drifts: list[dict[str, Any]] = []
    all_drifts: list[float] = []

    epl_direct_drifts: list[float] = []
    epl_reproj_drifts: list[float] = []
    epl_db2_expanded: dict[str, tuple[float, float]] = {}
    epl_db2_classic: dict[str, tuple[float, float]] = {}

    for a in ach_zh:
        root_tree = int(a["Criteria_tree"])
        stack = [root_tree]
        c43: list[tuple[int, str, str, int]] = []
        while stack:
            tid = stack.pop()
            for ch in ct_children.get(tid, []):
                cid = int(ch["CriteriaID"])
                if cid > 0 and cid in crit and int(crit[cid]["Type"]) == 43:
                    ct_id = int(ch["ID"])
                    c43.append((ct_id, ch["Description_lang"], ct_en.get(ct_id, ""), int(crit[cid]["Asset"])))
                stack.append(int(ch["ID"]))
        if not c43:
            continue

        votes: dict[int, int] = {}
        for _, _, _, wmo_id in c43:
            o = wmo_by_id.get(wmo_id)
            if not o:
                continue
            mid_cand = art_to_uimap.get(int(o["UiMapArtID"]))
            if mid_cand:
                votes[mid_cand] = votes.get(mid_cand, 0) + 3
            for ak in ("AreaID_0", "AreaID_1", "AreaID_2", "AreaID_3"):
                aid = int(o[ak])
                if aid > 0 and aid in area_zh:
                    pid = int(area_zh[aid]["ParentAreaID"]) or aid
                    if pid in area_to_uimap:
                        m2 = area_to_uimap[pid]
                        votes[m2] = votes.get(m2, 0) + 1
        mid = max(votes.items(), key=lambda kv: kv[1])[0] if votes else uimap_by_zh.get(a["Title_lang"].replace("探索", "").strip())
        if not mid:
            continue

        nav_list = nav_zones.get(mid, [])
        nav_by_zh = {item["zh"]: item for item in nav_list}
        seen_zh: set[str] = set()
        zone_entries: list[dict[str, Any]] = []

        for _, zh_desc, en_desc, wmo_id in c43:
            seen_zh.add(zh_desc)
            o = wmo_by_id.get(wmo_id)
            if not o:
                missing_criteria.append(
                    {"mapId": mid, "zone": uimap_zh.get(mid, ""), "zh": zh_desc, "en": en_desc, "reason": f"WMO {wmo_id} missing"}
                )
                continue

            raw_x, raw_y = _overlay_center_pct(o)
            exp_x, exp_y = raw_x, raw_y
            if mid in REPROJECT_CLASSIC_TO_FOREVER_MAPS and mid in b_cls and mid in b_for:
                exp_x, exp_y = _reproject_pct(raw_x, raw_y, b_cls[mid], b_for[mid])

            if mid == 1423:
                epl_db2_classic[zh_desc] = (raw_x, raw_y)
                epl_db2_expanded[zh_desc] = (exp_x, exp_y)

            zone_entries.append({"zh": zh_desc, "en": en_desc, "x": round(exp_x, 1), "y": round(exp_y, 1)})

            nav_item = nav_by_zh.get(zh_desc)
            if not nav_item:
                missing_criteria.append(
                    {
                        "mapId": mid,
                        "zone": uimap_zh.get(mid, ""),
                        "zh": zh_desc,
                        "en": en_desc,
                        "db2X": round(exp_x, 1),
                        "db2Y": round(exp_y, 1),
                        "reason": "missing_in_navigator",
                    }
                )
                continue

            if en_desc and nav_item["en"] != en_desc:
                en_mismatches.append(
                    {"mapId": mid, "zone": uimap_zh.get(mid, ""), "zh": zh_desc, "navEn": nav_item["en"], "db2En": en_desc}
                )

            dist = math.hypot(exp_x - nav_item["x"], exp_y - nav_item["y"])
            all_drifts.append(dist)
            if mid == 1423:
                epl_direct_drifts.append(math.hypot(raw_x - nav_item["x"], raw_y - nav_item["y"]))
                epl_reproj_drifts.append(dist)

            if dist >= drift_threshold:
                coord_drifts.append(
                    {
                        "mapId": mid,
                        "zone": uimap_zh.get(mid, ""),
                        "zh": zh_desc,
                        "en": en_desc,
                        "nav": [nav_item["x"], nav_item["y"]],
                        "db2": [round(exp_x, 1), round(exp_y, 1)],
                        "drift": round(dist, 2),
                    }
                )

        db2_zones[mid] = zone_entries
        for item in nav_list:
            if item["zh"] not in seen_zh:
                extra_landmarks.append(
                    {"mapId": mid, "zone": uimap_zh.get(mid, ""), "zh": item["zh"], "en": item["en"]}
                )

    for mid in sorted(set(nav_zones.keys()) - set(db2_zones.keys())):
        for item in nav_zones[mid]:
            extra_landmarks.append({"mapId": mid, "zone": uimap_zh.get(mid, str(mid)), "zh": item["zh"], "en": item["en"]})

    # ------------------------------------------------------------------
    # 3. Audit RoadGraph.lua (FALLBACK_ZONE_BOUNDS, RAW_NODES, RAW_EDGES, EPL)
    # ------------------------------------------------------------------
    rg_bounds, rg_nodes, rg_edges = parse_roadgraph(rg_path)
    bounds_drifts: list[dict[str, Any]] = []
    missing_rg_zones: list[dict[str, Any]] = []
    for mid, rb in sorted(rg_bounds.items()):
        fb = b_for.get(mid)
        if not fb:
            bounds_drifts.append({"mapId": mid, "zone": uimap_zh.get(mid, str(mid)), "reason": "map_missing_in_db2"})
            continue
        max_yd = max(abs(rb[k] - fb[k]) for k in ("top", "bottom", "left", "right"))
        if max_yd > bounds_threshold or rb["inst"] != fb["inst"]:
            bounds_drifts.append(
                {
                    "mapId": mid,
                    "zone": uimap_zh.get(mid, ""),
                    "instRg": rb["inst"],
                    "instDb2": fb["inst"],
                    "maxYardDrift": round(max_yd, 2),
                }
            )

    for mid in sorted(db2_zones.keys()):
        if mid not in rg_bounds:
            missing_rg_zones.append({"mapId": mid, "zone": uimap_zh.get(mid, str(mid))})

    node_ids: set[str] = set()
    dup_node_ids: list[str] = []
    invalid_nodes: list[dict[str, Any]] = []
    node_by_id: dict[str, dict[str, Any]] = {}
    for n in rg_nodes:
        nid = n["id"]
        if nid in node_ids:
            dup_node_ids.append(nid)
        node_ids.add(nid)
        node_by_id[nid] = n
        if n["mapId"] not in rg_bounds or not (0.0 <= n["x"] <= 100.0 and 0.0 <= n["y"] <= 100.0):
            invalid_nodes.append(n)

    dangling_edges: list[dict[str, str]] = []
    for u, v in rg_edges:
        if u not in node_ids or v not in node_ids:
            dangling_edges.append({"from": u, "to": v})

    # EPL expanded-canvas RoadGraph node verification
    epl_road_checks: list[dict[str, Any]] = []
    for nid, lm_zh in EPL_ROAD_ANCHORS.items():
        node = node_by_id.get(nid)
        if not node or lm_zh not in epl_db2_expanded or lm_zh not in epl_db2_classic:
            continue
        ex, ey = epl_db2_expanded[lm_zh]
        cx, cy = epl_db2_classic[lm_zh]
        d_exp = math.hypot(node["x"] - ex, node["y"] - ey)
        d_cls = math.hypot(node["x"] - cx, node["y"] - cy)
        epl_road_checks.append(
            {
                "nodeId": nid,
                "landmark": lm_zh,
                "nodeCoord": [node["x"], node["y"]],
                "expandedCoord": [round(ex, 1), round(ey, 1)],
                "classicCoord": [round(cx, 1), round(cy, 1)],
                "driftExpanded": round(d_exp, 2),
                "driftClassic": round(d_cls, 2),
                "alignedToExpanded": d_exp < d_cls,
            }
        )

    epl_bounds_drift = 0.0
    if 1423 in rg_bounds and 1423 in b_for:
        epl_bounds_drift = round(max(abs(rg_bounds[1423][k] - b_for[1423][k]) for k in ("top", "bottom", "left", "right")), 2)

    epl_nav_avg_expanded = round(sum(epl_reproj_drifts) / len(epl_reproj_drifts), 3) if epl_reproj_drifts else None
    epl_nav_avg_classic = round(sum(epl_direct_drifts) / len(epl_direct_drifts), 3) if epl_direct_drifts else None
    epl_nav_max_expanded = round(max(epl_reproj_drifts), 3) if epl_reproj_drifts else None
    epl_road_all_aligned = all(c["alignedToExpanded"] for c in epl_road_checks) if epl_road_checks else False
    epl_pass = (
        bool(epl_reproj_drifts)
        and (epl_nav_max_expanded is not None and epl_nav_max_expanded < drift_threshold)
        and epl_bounds_drift <= bounds_threshold
        and epl_road_all_aligned
    )

    ok = (
        len(missing_criteria) == 0
        and len(extra_landmarks) == 0
        and len(coord_drifts) == 0
        and len(bounds_drifts) == 0
        and len(missing_rg_zones) == 0
        and len(dup_node_ids) == 0
        and len(invalid_nodes) == 0
        and len(dangling_edges) == 0
        and (epl_pass if b_cls else True)
    )

    return {
        "ok": ok,
        "db2Dir": str(db2_dir),
        "classicBoundsAvailable": bool(b_cls),
        "driftThreshold": drift_threshold,
        "boundsThreshold": bounds_threshold,
        "navigator": {
            "db2Zones": len(db2_zones),
            "db2Criteria": sum(len(v) for v in db2_zones.values()),
            "navZones": len(nav_zones),
            "navLandmarks": sum(len(v) for v in nav_zones.values()),
            "checked": len(all_drifts),
            "maxDrift": round(max(all_drifts), 3) if all_drifts else 0.0,
            "meanDrift": round(sum(all_drifts) / len(all_drifts), 3) if all_drifts else 0.0,
            "missingCriteria": missing_criteria,
            "extraLandmarks": extra_landmarks,
            "enMismatches": en_mismatches,
            "driftsOverThreshold": sorted(coord_drifts, key=lambda r: -r["drift"]),
        },
        "eplExpandedCanvas": {
            "passed": epl_pass if b_cls else None,
            "navCriteriaCount": len(epl_reproj_drifts),
            "navAvgDriftExpanded": epl_nav_avg_expanded,
            "navMaxDriftExpanded": epl_nav_max_expanded,
            "navAvgDriftUnprojectedClassic": epl_nav_avg_classic,
            "roadGraphBoundsMaxYardDrift": epl_bounds_drift,
            "roadNodesAlignedToExpanded": epl_road_all_aligned,
            "roadNodeChecks": epl_road_checks,
        },
        "canvasShiftsClassicToForever": canvas_shifts,
        "roadGraph": {
            "boundsCount": len(rg_bounds),
            "nodesCount": len(rg_nodes),
            "edgesCount": len(rg_edges),
            "boundsDrifts": bounds_drifts,
            "missingExploreZones": missing_rg_zones,
            "duplicateNodeIds": dup_node_ids,
            "invalidNodes": invalid_nodes,
            "danglingEdges": dangling_edges,
        },
        "_db2ZonesData": db2_zones,
        "_uimapZh": uimap_zh,
        "_uimapEn": uimap_en,
    }


def emit_navigator_lua_snippet(report: dict[str, Any], out_path: Path) -> None:
    """Write a DB2-derived EXPLORE_LANDMARKS_RAW Lua table snippet for easy patch updates."""
    zones = report["_db2ZonesData"]
    uimap_zh = report["_uimapZh"]
    uimap_en = report["_uimapEn"]
    lines = ["local EXPLORE_LANDMARKS_RAW = {"]
    for mid in sorted(zones.keys()):
        entries = zones[mid]
        zh_z = uimap_zh.get(mid, str(mid))
        en_z = uimap_en.get(mid, "")
        lines.append(f"    [{mid}] = {{ -- {zh_z} / {en_z} ({len(entries)})")
        for i in range(0, len(entries), 2):
            pair = entries[i : i + 2]
            parts = []
            for e in pair:
                zh_s = e["zh"].replace('"', '\\"')
                en_s = e["en"].replace('"', '\\"')
                parts.append(f'{{ "{zh_s}", "{en_s}", {e["x"]:.1f}, {e["y"]:.1f} }}')
            lines.append("        " + ", ".join(parts) + ",")
        lines.append("    },")
    lines.append("}")
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def print_human_report(report: dict[str, Any]) -> None:
    nav = report["navigator"]
    epl = report["eplExpandedCanvas"]
    rg = report["roadGraph"]
    shifts = report["canvasShiftsClassicToForever"]

    print("=== ForeverTale Blizzard DB2 Coordinate & Canvas Audit ===")
    print(f"DB2 Source: {report['db2Dir']} (Classic ref bounds: {'YES' if report['classicBoundsAvailable'] else 'NO'})")
    print(
        f"[Navigator.lua] Zones: {nav['navZones']}/{nav['db2Zones']} | "
        f"Criteria: {nav['checked']}/{nav['db2Criteria']} | "
        f"Missing: {len(nav['missingCriteria'])} | Extra: {len(nav['extraLandmarks'])} | "
        f"EN diffs: {len(nav['enMismatches'])} | "
        f"Drifts >= {report['driftThreshold']}: {len(nav['driftsOverThreshold'])} "
        f"(mean={nav['meanDrift']:.3f}, max={nav['maxDrift']:.3f})"
    )
    for m in nav["missingCriteria"][:15]:
        print(f"  [MISSING] [{m['mapId']}] {m['zone']} / {m['zh']} ({m['en']}) -> {m.get('reason')}")
    for d in nav["driftsOverThreshold"][:15]:
        print(
            f"  [DRIFT]   [{d['mapId']}] {d['zone']} / {d['zh']}: "
            f"nav=({d['nav'][0]:.1f},{d['nav'][1]:.1f}) db2=({d['db2'][0]:.1f},{d['db2'][1]:.1f}) dist={d['drift']:.2f}"
        )

    if shifts:
        print(f"\n[Canvas Shifts Classic -> Forever] ({len(shifts)} maps changed):")
        for s in shifts:
            print(f"  [{s['mapId']}] {s['zone']} ({s['zoneEn']}): max shift = {s['maxYardShift']} yds")

    print(
        f"\n[EPL 1423 Expanded-Canvas Check] Status: "
        f"{'PASS' if epl['passed'] else ('SKIP (no classic ref)' if epl['passed'] is None else 'FAIL')}"
    )
    if epl["navCriteriaCount"]:
        print(
            f"  Navigator EPL ({epl['navCriteriaCount']} criteria): "
            f"avg_drift(1.60.1 expanded)={epl['navAvgDriftExpanded']} (max={epl['navMaxDriftExpanded']}) "
            f"vs avg_drift(stale Classic)={epl['navAvgDriftUnprojectedClassic']}"
        )
    print(
        f"  RoadGraph EPL: bounds_max_drift={epl['roadGraphBoundsMaxYardDrift']} yds | "
        f"anchor_nodes_aligned={sum(1 for c in epl['roadNodeChecks'] if c['alignedToExpanded'])}/{len(epl['roadNodeChecks'])}"
    )

    print(
        f"\n[RoadGraph.lua] Bounds: {rg['boundsCount']} (drifts>{report['boundsThreshold']}yd: {len(rg['boundsDrifts'])}, "
        f"missing explore zones: {len(rg['missingExploreZones'])}) | "
        f"Nodes: {rg['nodesCount']} (dup: {len(rg['duplicateNodeIds'])}, invalid: {len(rg['invalidNodes'])}) | "
        f"Edges: {rg['edgesCount']} (dangling: {len(rg['danglingEdges'])})"
    )
    for bd in rg["boundsDrifts"][:15]:
        print(f"  [BOUNDS]  [{bd['mapId']}] {bd.get('zone', '')}: {bd}")
    for de in rg["danglingEdges"][:10]:
        print(f"  [EDGE]    dangling {de['from']} -> {de['to']}")

    print(f"\nOVERALL RESULT: {'PASS' if report['ok'] else 'FAIL'}")


def build_parser() -> argparse.ArgumentParser:
    root = _repo_root()
    parser = argparse.ArgumentParser(
        description="Audit ForeverTale Navigator.lua & RoadGraph.lua against Blizzard DB2 CSVs (local or wago.tools)."
    )
    parser.add_argument(
        "--db2-dir",
        type=Path,
        default=root / ".cache" / "db2",
        help="Directory containing Blizzard DB2 CSV files (or target cache directory when using --fetch).",
    )
    parser.add_argument(
        "--fetch",
        action="store_true",
        help="Download missing DB2 CSVs from wago.tools into --db2-dir before auditing.",
    )
    parser.add_argument(
        "--force-fetch",
        action="store_true",
        help="Re-download all DB2 CSVs from wago.tools even if cached locally (implies --fetch).",
    )
    parser.add_argument(
        "--build",
        default=DEFAULT_FOREVER_BUILD,
        help=f"WoW Forever build version for wago.tools (default: {DEFAULT_FOREVER_BUILD}).",
    )
    parser.add_argument(
        "--classic-build",
        default=DEFAULT_CLASSIC_BUILD,
        help=f"Classic Era reference build for expanded-canvas comparison (default: {DEFAULT_CLASSIC_BUILD}).",
    )
    parser.add_argument(
        "--navigator",
        type=Path,
        default=root / "addon" / "ForeverTale" / "Systems" / "Navigator.lua",
        help="Path to addon/ForeverTale/Systems/Navigator.lua.",
    )
    parser.add_argument(
        "--roadgraph",
        type=Path,
        default=root / "addon" / "ForeverTale" / "Systems" / "RoadGraph.lua",
        help="Path to addon/ForeverTale/Systems/RoadGraph.lua.",
    )
    parser.add_argument(
        "--drift-threshold",
        type=float,
        default=5.0,
        help="Report Navigator landmark coordinate drift >= this many map units (default: 5.0).",
    )
    parser.add_argument(
        "--bounds-threshold",
        type=float,
        default=1.0,
        help="Report RoadGraph FALLBACK_ZONE_BOUNDS drift > this many world yards (default: 1.0).",
    )
    parser.add_argument(
        "--emit-lua",
        type=Path,
        default=None,
        help="Optional output path to emit a refreshed DB2-derived EXPLORE_LANDMARKS_RAW Lua snippet.",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Output machine-readable JSON audit report to stdout.",
    )
    parser.add_argument(
        "--strict",
        action="store_true",
        help="Exit with code 1 if any missing criteria, coordinate/bounds drift, or EPL check fails.",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.fetch or args.force_fetch:
        fetched = fetch_db2_tables(
            args.db2_dir,
            forever_build=args.build,
            classic_build=args.classic_build,
            force=args.force_fetch,
        )
        if not args.json:
            print(f"[wago.tools] Fetched {len(fetched)} CSV tables into {args.db2_dir}")

    report = run_audit(
        db2_dir=args.db2_dir,
        nav_path=args.navigator,
        rg_path=args.roadgraph,
        drift_threshold=args.drift_threshold,
        bounds_threshold=args.bounds_threshold,
    )

    if args.emit_lua:
        emit_navigator_lua_snippet(report, args.emit_lua)
        if not args.json:
            print(f"[emit-lua] Wrote refreshed EXPLORE_LANDMARKS_RAW snippet to {args.emit_lua}")

    public_report = {k: v for k, v in report.items() if not k.startswith("_")}
    if args.json:
        print(json.dumps(public_report, ensure_ascii=False, indent=2))
    else:
        print_human_report(report)

    if args.strict and not report["ok"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
