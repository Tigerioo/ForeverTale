"""Sync SavedVariables Lua files into SQLite, watch for changes, and seed demo journeys."""

from __future__ import annotations

import argparse
import hashlib
import re
import sqlite3
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Callable

from watchdog.events import FileSystemEvent, FileSystemEventHandler
from watchdog.observers import Observer

from .db import DEFAULT_DB_PATH, get_connection, init_db, ts_to_iso, upsert_character_bundle
from .saved_variables import latest_char_timestamp, parse_journal

# WoW screenshot filename format: WoWScrnShot_112826_194512.jpg (MMDDYY_HHMMSS)
_SCREENSHOT_RE = re.compile(r"WoWScrnShot_(\d{2})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})")

DEFAULT_MAC_WOW_ROOT = Path("/Applications/World of Warcraft")
FLAVOR_DIRS = ("_forever_", "_classic_era_", "_classic_", "_retail_")


def _candidate_wow_roots() -> list[Path]:
    roots: list[Path] = [DEFAULT_MAC_WOW_ROOT]
    volumes = Path("/Volumes")
    if volumes.exists():
        for vol in volumes.iterdir():
            if not vol.is_dir() or vol.name.startswith("."):
                continue
            for rel in ("Games/World of Warcraft", "World of Warcraft"):
                candidate = vol / rel
                if candidate.exists():
                    roots.append(candidate)
    return roots


def discover_saved_variables(wow_root: Path | None = None) -> list[Path]:
    """Find ForeverTale.lua (and legacy AzerothChronicle.lua) files across installed WoW flavors."""
    roots = [wow_root] if wow_root is not None else _candidate_wow_roots()
    found: list[Path] = []
    for root in roots:
        if not root.exists():
            continue
        for flavor in FLAVOR_DIRS:
            wtf_account = root / flavor / "WTF" / "Account"
            if not wtf_account.exists():
                continue
            for acc_dir in wtf_account.iterdir():
                sv_dir = acc_dir / "SavedVariables"
                if not sv_dir.is_dir():
                    continue
                ft_path = sv_dir / "ForeverTale.lua"
                ac_path = sv_dir / "AzerothChronicle.lua"
                if ft_path.exists():
                    found.append(ft_path)
                elif ac_path.exists():
                    found.append(ac_path)
    return sorted(set(found))


def _build_screenshot_matcher(screenshots_dir: Path | None) -> Callable[[int | float | None], str] | None:
    if not screenshots_dir or not screenshots_dir.is_dir():
        return None
    indexed: list[tuple[float, str]] = []
    for f in screenshots_dir.iterdir():
        if not f.is_file() or f.suffix.lower() not in {".jpg", ".jpeg", ".png", ".tga"}:
            continue
        m = _SCREENSHOT_RE.search(f.name)
        if m:
            mm, dd, yy, hh, mi, ss = map(int, m.groups())
            try:
                dt = datetime(2000 + yy, mm, dd, hh, mi, ss)
            except ValueError:
                continue
            indexed.append((dt.timestamp(), str(f)))

    if not indexed:
        return None

    def matcher(epoch_ts: int | float | None) -> str:
        if not isinstance(epoch_ts, (int, float)) or epoch_ts <= 0:
            return ""
        best_path = ""
        best_diff = float("inf")
        for shot_ts, path in indexed:
            diff = abs(shot_ts - float(epoch_ts))
            if diff == best_diff:
                best_path = ""  # equally close screenshots are ambiguous
            elif diff < best_diff:
                best_diff = diff
                best_path = path
        return best_path if best_diff <= 20.0 else ""

    return matcher


def _record_source(
    conn: sqlite3.Connection,
    guid: str,
    kind: str,
    root: dict[str, Any],
    digest: str,
    observed: str,
) -> None:
    conn.execute(
        """
        INSERT INTO character_sources
          (char_guid, source_kind, schema_version, addon_version, source_sha256, observed_at, imported_at)
        VALUES (?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(char_guid) DO UPDATE SET
            source_kind = excluded.source_kind,
            schema_version = excluded.schema_version,
            addon_version = excluded.addon_version,
            source_sha256 = excluded.source_sha256,
            observed_at = excluded.observed_at,
            imported_at = excluded.imported_at
        """,
        (guid, kind, root.get("schemaVersion"), root.get("addonVersion"), digest, observed,
         datetime.now(timezone.utc).isoformat()),
    )


def sync_lua_file(
    lua_path: Path | str,
    db_path: Path | str = DEFAULT_DB_PATH,
    screenshots_dir: Path | None = None,
    *,
    merged: bool = False,
) -> dict[str, dict[str, int]]:
    """Parse one ForeverTale.lua (or legacy AzerothChronicle.lua) file and upsert all characters into SQLite."""
    path = Path(lua_path)
    raw = path.read_bytes()
    key, root = parse_journal(raw)
    digest = hashlib.sha256(raw).hexdigest()
    kind = "merged" if merged else ("savedvariables" if key == "ForeverTaleDB" else "legacy")
    characters = root["characters"]
    account_heritage = root.get("accountHeritage")
    account_heritage_cats = root.get("accountHeritageCats")

    if screenshots_dir is None and path.parent.name == "SavedVariables" and not merged:
        # Infer <wow_flavor>/Screenshots from <wow_flavor>/WTF/Account/<ACC>/SavedVariables/file.lua
        try:
            flavor_root = path.parents[4]
            candidate = flavor_root / "Screenshots"
            if candidate.exists():
                screenshots_dir = candidate
        except IndexError:
            screenshots_dir = None

    matcher = _build_screenshot_matcher(screenshots_dir)
    summary: dict[str, dict[str, int]] = {}

    init_db(db_path)
    with get_connection(db_path) as conn:
        # Serialize the freshness check with the writes. A failure on any one
        # character rolls back this entire file, including its provenance.
        conn.execute("BEGIN IMMEDIATE")
        for char_guid, char_data in characters.items():
            observed = ts_to_iso(latest_char_timestamp(char_data))
            prev = conn.execute(
                """SELECT c.class_token, c.game_flavor, s.source_kind, s.observed_at
                   FROM characters c LEFT JOIN character_sources s USING (char_guid)
                   WHERE c.char_guid = ?""", (char_guid,),
            ).fetchone()
            if prev:
                meta = char_data.get("meta", {})
                if prev["source_kind"] == "demo" or any(
                    meta.get(k) and prev[col] and meta[k] != prev[col]
                    for k, col in (("classToken", "class_token"), ("flavor", "game_flavor"))
                ):
                    raise ValueError("同一角色标识对应不同的游戏版本、职业或演示记录，请核对存档")
                if (prev["observed_at"] or "") > observed:
                    raise ValueError("存档中的角色记录早于已导入数据，本次文件未导入")

            # Schema v8 rewrites these streams in place, coalescing and folding
            # older events into totals. Reconcile the complete projection together
            # so each second and copper is counted once, even after a rollup.
            if root.get("schemaVersion") == 8:
                for stream, rollup, table in (
                    ("goldLedger", "rolledUpGold", "gold_ledger"),
                    ("zoneSessions", "zoneTimeTotals", "zone_sessions"),
                ):
                    if stream in char_data and (
                        char_data[stream] or char_data.get(rollup) or char_data.get("summary", {}).get(rollup)
                    ):
                        conn.execute(f"DELETE FROM {table} WHERE char_guid = ?", (char_guid,))
                        if table == "gold_ledger":
                            conn.execute("DELETE FROM gold_rollup_counts WHERE char_guid = ?", (char_guid,))
            summary[char_guid] = upsert_character_bundle(
                conn, char_guid, char_data, screenshot_matcher=matcher,
                account_heritage=account_heritage, account_heritage_cats=account_heritage_cats,
            )
            _record_source(conn, char_guid, kind, root, digest, observed)
        if path.read_bytes() != raw:
            raise ValueError("导入过程中存档已发生变化，已撤销本次导入，请重试")
    return summary


class _SavedVarsHandler(FileSystemEventHandler):
    def __init__(self, target_files: set[Path], db_path: Path) -> None:
        self._targets = {p.resolve() for p in target_files}
        self._db_path = db_path
        self._last_sync: dict[Path, tuple[int, int, int]] = {}

    def on_modified(self, event: FileSystemEvent) -> None:
        self._handle(Path(str(event.src_path)))

    def on_created(self, event: FileSystemEvent) -> None:
        self._handle(Path(str(event.src_path)))

    def on_moved(self, event: FileSystemEvent) -> None:
        self._handle(Path(str(event.dest_path)))

    @staticmethod
    def _signature(path: Path) -> tuple[int, int, int]:
        info = path.stat()
        return info.st_ino, info.st_size, info.st_mtime_ns

    def _handle(self, path: Path) -> None:
        resolved = path.resolve()
        if resolved not in self._targets:
            return
        # Deduplicate only successfully imported versions. A time-based cooldown
        # loses the final flush if the first event arrives during a partial write.
        delays = (0.15, 0.3, 0.6)
        for delay in delays:
            try:
                before = self._signature(resolved)
                if self._last_sync.get(resolved) == before:
                    return
                time.sleep(delay)
                if before != self._signature(resolved):
                    continue
                res = sync_lua_file(resolved, self._db_path)
                if before != self._signature(resolved):
                    continue
                self._last_sync[resolved] = before
                print(f"[ForeverTale] Synced {resolved.name}: {res}", flush=True)
                return
            except Exception as exc:  # Keep watching after a failed or incomplete write.
                if delay == delays[-1]:
                    print(f"[ForeverTale] Sync warning for {resolved}: {exc}", flush=True)
                    return
        print(f"[ForeverTale] File still changing, waiting for next event: {resolved}", flush=True)


def watch_saved_variables(lua_paths: list[Path], db_path: Path = DEFAULT_DB_PATH) -> None:
    """Continuously watch SavedVariables directories and sync on every logout/reload."""
    init_db(db_path)
    observer = Observer()
    handler = _SavedVarsHandler(set(lua_paths), db_path)
    watched_dirs = {p.parent.resolve() for p in lua_paths}
    for d in watched_dirs:
        d.mkdir(parents=True, exist_ok=True)
        observer.schedule(handler, str(d), recursive=False)
        print(f"[ForeverTale] Watching {d} ...", flush=True)

    observer.start()
    try:
        for p in lua_paths:
            if p.exists():
                handler._handle(p)
        while True:
            time.sleep(1.0)
    except KeyboardInterrupt:
        pass
    finally:
        observer.stop()
        observer.join()


def seed_demo_data(db_path: Path | str = DEFAULT_DB_PATH) -> dict[str, int]:
    """Populate a rich, realistic WoW Forever Lv.1-60 journey for instant preview."""
    init_db(db_path)
    base_dt = datetime(2026, 10, 12, 19, 30, tzinfo=timezone.utc)
    char_guid = "Player-Forever-0001"

    # Realistic 1..60 leveling curve (zones, hours, quests, gold)
    zone_bands = [
        (1, 10, 1429, "艾尔文森林", "北郡修道院", "迪菲亚恶徒"),
        (11, 18, 1436, "西部荒野", "哨兵岭", "迪菲亚掠夺者"),
        (19, 25, 1431, "暮色森林", "夜色镇", "缝合怪"),
        (26, 30, 1437, "湿地", "米奈希尔港", "黑铁矮人"),
        (31, 36, 1434, "荆棘谷", "反抗军营地", "荆棘谷猛虎"),
        (37, 40, 1419, "血色修道院", "武器库", "血色防御者"),
        (41, 46, 1446, "塔纳利斯", "加基森", "废土游荡者"),
        (47, 52, 1427, "灼热峡谷", "瑟银哨塔", "黑铁工头"),
        (53, 57, 1422, "西瘟疫之地", "冰风岗", "天灾食尸鬼"),
        (58, 60, 1423, "东瘟疫之地", "圣光之愿礼拜堂", "瘟疫犬"),
    ]

    def band_for(lv: int) -> tuple[int, str, str, str]:
        for lo, hi, mid, zn, sub, mob in zone_bands:
            if lo <= lv <= hi:
                return mid, zn, sub, mob
        return 1423, "东瘟疫之地", "圣光之愿礼拜堂", "天灾骑士"

    level_history = []
    zone_sessions = []
    quest_events = []
    combat_stats: dict[str, int] = {}
    death_records = []
    gold_ledger = []
    milestones = []
    sessions = []

    total_played = 0
    balance_copper = 0
    cur_dt = base_dt
    eid = 1

    def next_id() -> int:
        nonlocal eid
        val = eid
        eid += 1
        return val

    for lv in range(2, 61):
        # Smooth upward curve with noticeable speedup right after Lv.40 mount
        if lv <= 10:
            lvl_sec = 900 + lv * 220
        elif lv <= 30:
            lvl_sec = 3200 + (lv - 10) * 280
        elif lv <= 40:
            lvl_sec = 8600 + (lv - 30) * 420
        elif lv <= 45:
            lvl_sec = 9600 + (lv - 40) * 260  # mount speedup!
        else:
            lvl_sec = 10800 + (lv - 45) * 450

        total_played += lvl_sec
        cur_dt = cur_dt + timedelta(hours=max(2, lvl_sec / 2400))
        map_id, zone, subzone, mob = band_for(lv)
        ts = int(cur_dt.timestamp())

        trigger = f"完成任务：{zone}的试炼" if lv % 2 == 0 else f"击杀 {mob}"
        level_history.append(
            {
                "id": next_id(),
                "level": lv,
                "reachedAt": ts,
                "levelPlayedSec": lvl_sec,
                "totalPlayedSec": total_played,
                "mapId": map_id,
                "zone": zone,
                "subzone": subzone,
                "triggerSource": trigger,
            }
        )

        sid = f"demo-session-{lv:02d}"
        sessions.append(
            {
                "sessionId": sid,
                "loginAt": ts - lvl_sec,
                "logoutAt": ts,
                "activeSeconds": lvl_sec,
                "afkSeconds": int(lvl_sec * 0.08),
                "xpGained": lv * 1450,
                "copperDelta": lv * 4800,
                "startLevel": lv - 1,
                "endLevel": lv,
            }
        )

        # Split zone time: primary zone 78%, Stormwind/hub 22%
        zone_sessions.append(
            {
                "id": next_id(),
                "sessionId": sid,
                "level": lv,
                "mapId": map_id,
                "zone": zone,
                "subzone": subzone,
                "enteredAt": ts - lvl_sec,
                "leftAt": ts - int(lvl_sec * 0.22),
                "activeSeconds": int(lvl_sec * 0.78),
            }
        )
        zone_sessions.append(
            {
                "id": next_id(),
                "sessionId": sid,
                "level": lv,
                "mapId": 1453,
                "zone": "暴风城",
                "subzone": "贸易区",
                "enteredAt": ts - int(lvl_sec * 0.22),
                "leftAt": ts,
                "activeSeconds": int(lvl_sec * 0.22),
            }
        )

        # Quests per level
        q_count = 8 if lv < 20 else 11
        for qi in range(q_count):
            q_ts = ts - int(lvl_sec * (0.9 - qi * 0.07))
            reward_c = (lv * 240) + qi * 110
            quest_events.append(
                {
                    "id": next_id(),
                    "questId": lv * 100 + qi,
                    "title": f"{zone}委托 #{qi + 1}",
                    "level": lv,
                    "mapId": map_id,
                    "zone": zone,
                    "acceptedAt": q_ts - 1100,
                    "turnedInAt": q_ts,
                    "xpReward": lv * 165,
                    "copperReward": reward_c,
                }
            )
            balance_copper += reward_c
            gold_ledger.append(
                {
                    "id": next_id(),
                    "level": lv,
                    "mapId": map_id,
                    "zone": zone,
                    "recordedAt": q_ts,
                    "deltaCopper": reward_c,
                    "balanceCopper": balance_copper,
                    "category": "quest",
                }
            )

        # AH / loot income + repair expense
        ah_gain = lv * 14500 if lv >= 25 else lv * 3500
        balance_copper += ah_gain
        gold_ledger.append(
            {
                "id": next_id(),
                "level": lv,
                "mapId": 1453,
                "zone": "暴风城",
                "recordedAt": ts - 300,
                "deltaCopper": ah_gain,
                "balanceCopper": balance_copper,
                "category": "ah" if lv >= 25 else "loot",
            }
        )
        repair_cost = -(lv * 950)
        balance_copper = max(0, balance_copper + repair_cost)
        gold_ledger.append(
            {
                "id": next_id(),
                "level": lv,
                "mapId": map_id,
                "zone": zone,
                "recordedAt": ts - 120,
                "deltaCopper": repair_cost,
                "balanceCopper": balance_copper,
                "category": "repair",
            }
        )

        # Major Lv.40 mount purchase
        if lv == 40:
            mount_cost = -1000000  # 100g
            balance_copper = max(250000, balance_copper + mount_cost)
            gold_ledger.append(
                {
                    "id": next_id(),
                    "level": 40,
                    "mapId": 1453,
                    "zone": "暴风城",
                    "recordedAt": ts + 60,
                    "deltaCopper": mount_cost,
                    "balanceCopper": balance_copper,
                    "category": "mount",
                }
            )
            milestones.append(
                {
                    "id": next_id(),
                    "level": 40,
                    "occurredAt": ts + 60,
                    "type": "first_mount",
                    "title": "购入人生第一匹战马（告别 11 路公交！）",
                    "mapId": 1453,
                    "zone": "暴风城",
                    "subzone": "旧城区",
                    "detail": {"costGold": 100},
                }
            )

        # Combat stats
        d_str = cur_dt.strftime("%Y-%m-%d")
        c_key = f"{d_str}|{lv}|{map_id}|{1000 + lv}|{mob}|normal"
        combat_stats[c_key] = 45 + lv * 2
        if lv == 35:
            combat_stats[f"{d_str}|35|1434|731|虎王邦加拉什|elite"] = 1
            milestones.append(
                {
                    "id": next_id(),
                    "level": 35,
                    "occurredAt": ts - 200,
                    "type": "boss_kill",
                    "title": "击败精英：虎王邦加拉什（荆棘谷猎王之路）",
                    "mapId": 1434,
                    "zone": "荆棘谷",
                    "detail": {"npc": "虎王邦加拉什"},
                }
            )
        if lv == 39:
            milestones.append(
                {
                    "id": next_id(),
                    "level": 39,
                    "occurredAt": ts - 500,
                    "type": "custom_note",
                    "title": "和牧师【微风】连刷 11 次血色修道院，终于拿到赫洛德的护肩！",
                    "mapId": 1419,
                    "zone": "血色修道院",
                    "detail": {"author": "player"},
                }
            )
        if lv == 60:
            milestones.append(
                {
                    "id": next_id(),
                    "level": 60,
                    "occurredAt": ts,
                    "type": "level_up",
                    "title": "达成 Lv.60 满级纪念！艾泽拉斯新征程开启",
                    "mapId": 1423,
                    "zone": "东瘟疫之地",
                    "subzone": "圣光之愿礼拜堂",
                    "detail": {"totalPlayedHours": round(total_played / 3600, 1)},
                }
            )

    # Nemesis & dramatic deaths
    nemesis_deaths = [
        (14, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 142),
        (15, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 156),
        (15, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 164),
        (16, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 170),
        (16, 1436, "西部荒野", "迪菲亚掠夺者", "近战攻击", 98),
        (17, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 185),
        (17, 1436, "西部荒野", "迪菲亚掠夺者", "火球术", 191),
        (33, 1434, "荆棘谷", "虎王邦加拉什", "撕扯", 412),
        (34, 1434, "荆棘谷", "虎王邦加拉什", "猛击", 430),
        (34, 1434, "荆棘谷", "荆棘谷猛虎", "扑击", 310),
        (35, 1434, "荆棘谷", "血帆海盗", "枪击", 355),
        (38, 1419, "血色修道院", "赫洛德", "旋风斩", 680),
        (54, 1422, "西瘟疫之地", "天灾食尸鬼", "瘟疫撕咬", 520),
        (59, 1423, "东瘟疫之地", "血色大十字军", "神圣打击", 790),
    ]
    for i, (lv, mid, zn, killer, spell, dmg) in enumerate(nemesis_deaths):
        d_ts = int((base_dt + timedelta(days=i * 2 + 1)).timestamp())
        death_records.append(
            {
                "id": next_id(),
                "level": lv,
                "mapId": mid,
                "zone": zn,
                "diedAt": d_ts,
                "killerName": killer,
                "killingSpell": spell,
                "damageAmount": dmg,
            }
        )

    demo_char = {
        "meta": {
            "charGuid": char_guid,
            "name": "艾尔文之光",
            "realm": "无限一区 · 铁炉堡",
            "faction": "Alliance",
            "race": "人类",
            "classToken": "PALADIN",
            "className": "圣骑士",
            "flavor": "forever",
            "createdAt": int(base_dt.timestamp()),
        },
        "summary": {
            "currentLevel": 60,
            "totalPlayedSec": total_played,
            "levelPlayedSec": 0,
            "totalKills": sum(combat_stats.values()),
            "totalDeaths": len(death_records),
            "totalQuests": len(quest_events),
            "lastMoney": balance_copper,
        },
        "sessions": sessions,
        "levelHistory": level_history,
        "zoneSessions": zone_sessions,
        "questEvents": quest_events,
        "combatStats": combat_stats,
        "deathRecords": death_records,
        "goldLedger": gold_ledger,
        "milestones": milestones,
        "partyTime": {
            "微风-无限一区": {"seconds": 34200, "lastSeen": int(cur_dt.timestamp()), "className": "牧师"},
            "寒冰箭手-无限一区": {"seconds": 21600, "lastSeen": int(cur_dt.timestamp()), "className": "法师"},
            "铁壁老王-无限一区": {"seconds": 16800, "lastSeen": int(cur_dt.timestamp()), "className": "战士"},
        },
        "flightRecords": [
            {
                "id": next_id(),
                "level": 24,
                "startedAt": int((base_dt + timedelta(days=5)).timestamp()),
                "landedAt": int((base_dt + timedelta(days=5, seconds=132)).timestamp()),
                "durationSec": 132,
                "fromMapId": 1453,
                "fromZone": "暴风城",
                "fromSubzone": "贸易区",
                "toMapId": 1433,
                "toZone": "赤脊山",
                "toSubzone": "湖畔镇",
                "costCopper": 150,
            },
            {
                "id": next_id(),
                "level": 25,
                "startedAt": int((base_dt + timedelta(days=6)).timestamp()),
                "landedAt": int((base_dt + timedelta(days=6, seconds=136)).timestamp()),
                "durationSec": 136,
                "fromMapId": 1453,
                "fromZone": "暴风城",
                "fromSubzone": "贸易区",
                "toMapId": 1433,
                "toZone": "赤脊山",
                "toSubzone": "湖畔镇",
                "costCopper": 150,
            },
            {
                "id": next_id(),
                "level": 35,
                "startedAt": int((base_dt + timedelta(days=12)).timestamp()),
                "landedAt": int((base_dt + timedelta(days=12, seconds=248)).timestamp()),
                "durationSec": 248,
                "fromMapId": 1453,
                "fromZone": "暴风城",
                "fromSubzone": "贸易区",
                "toMapId": 1434,
                "toZone": "荆棘谷",
                "toSubzone": "藏宝海湾",
                "costCopper": 450,
            },
        ],
        "legacySnapshot": [
            {
                "id": 780,
                "catName": "探索",
                "name": "探索赤脊山",
                "completed": True,
                "cur": 11,
                "max": 11,
                "pct": 100,
                "isExplore": True,
                "zoneKey": "赤脊山",
                "missing": [],
                "earnedDate": "2026-10-18",
            },
            {
                "id": 778,
                "catName": "探索",
                "name": "探索暮色森林",
                "completed": False,
                "cur": 9,
                "max": 11,
                "pct": 82,
                "isExplore": True,
                "zoneKey": "暮色森林",
                "missing": ["乌鸦岭墓地", "黎明森林"],
                "earnedDate": "",
            },
            {
                "id": 9001,
                "catName": "职业传承",
                "name": "圣骑士之路：达到 60 级",
                "completed": True,
                "cur": 60,
                "max": 60,
                "pct": 100,
                "isExplore": False,
                "zoneKey": "",
                "missing": [],
                "earnedDate": "2026-11-20",
            },
        ],
        "legacyUnlocks": [
            {
                "id": next_id(),
                "achievementId": 780,
                "name": "探索赤脊山",
                "catName": "探索",
                "isExplore": True,
                "level": 26,
                "mapId": 1433,
                "zone": "赤脊山",
                "subzone": "撕裂者营地",
                "zoneSecondsAtUnlock": 2880,
                "unlockedAt": int((base_dt + timedelta(days=6)).timestamp()),
            },
            {
                "id": next_id(),
                "achievementId": 9001,
                "name": "圣骑士之路：达到 60 级",
                "catName": "职业传承",
                "isExplore": False,
                "level": 60,
                "mapId": 1423,
                "zone": "东瘟疫之地",
                "subzone": "圣光之愿礼拜堂",
                "zoneSecondsAtUnlock": 3600,
                "unlockedAt": int(cur_dt.timestamp()),
            },
        ],
    }

    with get_connection(db_path) as conn:
        conn.execute("BEGIN IMMEDIATE")
        row = conn.execute(
            """SELECT source_kind FROM characters LEFT JOIN character_sources USING (char_guid)
               WHERE char_guid = ?""", (char_guid,),
        ).fetchone()
        if row and row["source_kind"] != "demo":
            raise ValueError("演示角色与本地角色标识冲突，未写入演示数据")
        counts = upsert_character_bundle(conn, char_guid, demo_char)
        _record_source(conn, char_guid, "demo", {}, "", "")
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description="ForeverTale SavedVariables -> SQLite Sync CLI")
    parser.add_argument("--lua", type=Path, help="Path to ForeverTale.lua (or legacy AzerothChronicle.lua)")
    parser.add_argument("--db", type=Path, default=DEFAULT_DB_PATH, help="SQLite DB path")
    parser.add_argument("--watch", action="store_true", help="Continuously watch SavedVariables changes")
    parser.add_argument("--seed-demo", action="store_true", help="Seed realistic Lv.1-60 Forever demo data")
    args = parser.parse_args()

    if args.seed_demo:
        counts = seed_demo_data(args.db)
        print(f"[ForeverTale] Demo journey seeded into {args.db}: {counts}")
        return

    targets = [args.lua] if args.lua else discover_saved_variables()
    if not targets:
        print(
            "[ForeverTale] 未自动发现 ForeverTale.lua（或旧版 AzerothChronicle.lua）。\n"
            "请先将插件安装到 WoW 无限服并登录/下线一次，或通过 --lua 指定文件路径，\n"
            "也可以运行 `azeroth-sync --seed-demo` 先体验演示数据。"
        )
        return

    if args.watch:
        watch_saved_variables(targets, args.db)
    else:
        for p in targets:
            res = sync_lua_file(p, args.db)
            print(f"[ForeverTale] Synced {p} -> {args.db}: {res}")


if __name__ == "__main__":
    main()
