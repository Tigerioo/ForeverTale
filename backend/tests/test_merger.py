"""Tests for multi-PC CRDT lossless SavedVariables merger, Lua serializer, and private Git sync."""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

from azeroth_chronicle.lua_parser import parse_saved_variables
from azeroth_chronicle.merger import (
    dump_saved_variables,
    load_db_from_lua_file,
    merge_saved_variables_dicts,
    sync_multi_pc,
)


def _sample_mac_db() -> dict:
    return {
        "schemaVersion": 5,
        "addonVersion": "0.9.0",
        "settings": {"hudMode": "card", "hudLocked": True},
        "characters": {
            "Player-Forever-100": {
                "meta": {
                    "charGuid": "Player-Forever-100",
                    "name": "陌上猛虎",
                    "realm": "无限服",
                    "className": "战士",
                    "createdAt": 1795800000,
                },
                "nextEventId": 10,
                "summary": {
                    "currentLevel": 26,
                    "totalPlayedSec": 200000,
                    "levelPlayedSec": 5000,
                    "totalKills": 40,
                    "totalDeaths": 1,
                    "totalQuests": 1,
                    "lastMoney": 70000,
                    "highestGoldSeen": 70000,
                    "totalFlights": 1,
                    "totalFlightSeconds": 180,
                    "legacyTotal": 111,
                    "legacyCompleted": 4,
                    "bossFirstKills": {"范克里夫": 1},
                    "levelZoneSeconds": {"赤脊山": 3600},
                },
                "sessions": [
                    {"sessionId": "mac-s1", "loginAt": 1795900000, "logoutAt": 1795903600, "activeSeconds": 3600, "endLevel": 26}
                ],
                "levelHistory": [
                    {"level": 26, "reachedAt": 1795901000, "levelPlayedSec": 12000, "zone": "赤脊山", "triggerSource": "任务"}
                ],
                "zoneSessions": [
                    {"id": 1, "sessionId": "mac-s1", "level": 26, "mapId": 1433, "zone": "赤脊山", "enteredAt": 1795900000, "leftAt": 1795903600, "activeSeconds": 3600}
                ],
                "questEvents": [
                    {"id": 1, "questId": 128, "title": "悬赏：黑石氏族", "level": 26, "mapId": 1433, "zone": "赤脊山", "turnedInAt": 1795902000}
                ],
                "combatStats": {"2026-11-30|26|1433|440|黑石勇士|normal": 15},
                "deathRecords": [
                    {"id": 1, "diedAt": 1795901500, "level": 26, "mapId": 1433, "zone": "赤脊山", "killerName": "黑石勇士"}
                ],
                "goldLedger": [
                    {"id": 1, "recordedAt": 1795902000, "level": 26, "category": "quest", "zone": "赤脊山", "deltaCopper": 5000, "balanceCopper": 70000}
                ],
                "milestones": [
                    {"id": 1, "type": "custom_note", "occurredAt": 1795902500, "level": 26, "zone": "赤脊山", "title": "Mac上写下的随笔"}
                ],
                "partyTime": {"老王": {"className": "牧师", "seconds": 1800, "lastSeen": 1795903000}},
                "flightRecords": [
                    {"id": 1, "startedAt": 1795903100, "fromZone": "赤脊山", "toZone": "暴风城", "durationSec": 180, "costCopper": 50}
                ],
                "legacySnapshot": [
                    {"id": 780, "name": "探索赤脊山", "completed": True, "cur": 10, "max": 10, "pct": 100, "missing": []},
                    {"id": 802, "name": "探索西部荒野", "completed": False, "cur": 12, "max": 14, "pct": 86, "missing": ["灯塔", "矿洞"]},
                ],
                "legacyUnlocks": [],
                "gearCatalog": {
                    5191: {"itemId": 5191, "name": "残酷倒钩", "quality": 3, "equippedSec": 3600, "killsWith": 15, "firstLevel": 19, "minLevel": 19, "maxLevel": 26, "firstSeenAt": 1795850000, "lastSeenAt": 1795903600}
                },
                "gearHistory": [
                    {"id": 1, "occurredAt": 1795900500, "level": 26, "zone": "赤脊山", "slotId": 16, "slotName": "主手", "itemId": 5191, "name": "残酷倒钩", "quality": 3}
                ],
                "armorySnapshot": {
                    "updatedAt": 1795903600,
                    "categories": [{"id": 14, "name": "单手剑", "isWeapon": True, "collected": 12, "total": 86, "pct": 14}],
                },
            }
        },
    }


def _sample_win_db() -> dict:
    return {
        "schemaVersion": 5,
        "addonVersion": "0.9.0",
        "settings": {"hudMode": "card", "alertPill": True},
        "characters": {
            "Player-Forever-100": {
                "meta": {
                    "charGuid": "Player-Forever-100",
                    "name": "陌上猛虎",
                    "realm": "无限服",
                    "className": "战士",
                    "createdAt": 1795800000,
                },
                "nextEventId": 8,
                "summary": {
                    "currentLevel": 27,
                    "totalPlayedSec": 212000,
                    "levelPlayedSec": 2400,
                    "totalKills": 55,
                    "totalDeaths": 1,
                    "totalQuests": 1,
                    "lastMoney": 92000,
                    "highestGoldSeen": 95000,
                    "totalFlights": 1,
                    "totalFlightSeconds": 210,
                    "legacyTotal": 111,
                    "legacyCompleted": 5,
                    "bossFirstKills": {"阿鲁高": 1},
                    "levelZoneSeconds": {"暮色森林": 4200},
                },
                "sessions": [
                    {"sessionId": "win-s1", "loginAt": 1795950000, "logoutAt": 1795955000, "activeSeconds": 4800, "endLevel": 27}
                ],
                "levelHistory": [
                    {"level": 27, "reachedAt": 1795953000, "levelPlayedSec": 14000, "zone": "暮色森林", "triggerSource": "任务"}
                ],
                "zoneSessions": [
                    # Deliberately collides with id=1 from Mac!
                    {"id": 1, "sessionId": "win-s1", "level": 27, "mapId": 1431, "zone": "暮色森林", "enteredAt": 1795950000, "leftAt": 1795955000, "activeSeconds": 4800}
                ],
                "questEvents": [
                    {"id": 1, "questId": 245, "title": "夜色镇的威胁", "level": 27, "mapId": 1431, "zone": "暮色森林", "turnedInAt": 1795952500}
                ],
                "combatStats": {"2026-11-30|27|1431|520|缝合怪|elite": 3},
                "deathRecords": [
                    {"id": 1, "diedAt": 1795951800, "level": 27, "mapId": 1431, "zone": "暮色森林", "killerName": "缝合怪"}
                ],
                "goldLedger": [
                    {"id": 1, "recordedAt": 1795952500, "level": 27, "category": "ah", "zone": "暴风城", "deltaCopper": 22000, "balanceCopper": 92000}
                ],
                "milestones": [
                    {"id": 1, "type": "custom_note", "occurredAt": 1795954000, "level": 27, "zone": "暮色森林", "title": "Win台式机随笔：暮色真吓人"}
                ],
                "partyTime": {"阿强": {"className": "法师", "seconds": 2400, "lastSeen": 1795954500}},
                "flightRecords": [
                    {"id": 1, "startedAt": 1795954600, "fromZone": "暮色森林", "toZone": "暴风城", "durationSec": 210, "costCopper": 60}
                ],
                "legacySnapshot": [
                    {"id": 802, "name": "探索西部荒野", "completed": True, "cur": 14, "max": 14, "pct": 100, "missing": []},
                ],
                "legacyUnlocks": [],
                "gearCatalog": {
                    5191: {"itemId": 5191, "name": "残酷倒钩", "quality": 3, "equippedSec": 7200, "killsWith": 30, "firstLevel": 19, "minLevel": 19, "maxLevel": 27, "firstSeenAt": 1795850000, "lastSeenAt": 1795955000}
                },
                "gearHistory": [
                    {"id": 1, "occurredAt": 1795953500, "level": 27, "zone": "暮色森林", "slotId": 16, "slotName": "主手", "itemId": 6622, "name": "黑石战剑", "quality": 3}
                ],
                "armorySnapshot": {
                    "updatedAt": 1795955000,
                    "categories": [{"id": 14, "name": "单手剑", "isWeapon": True, "collected": 15, "total": 86, "pct": 17}],
                },
            }
        },
    }


def test_merge_lossless_idempotent_and_lua_roundtrip(tmp_path: Path) -> None:
    mac = _sample_mac_db()
    win = _sample_win_db()

    merged = merge_saved_variables_dicts([mac, win])
    ch = merged["characters"]["Player-Forever-100"]

    assert ch["summary"]["currentLevel"] == 27
    assert ch["summary"]["totalPlayedSec"] == 212000
    assert ch["summary"]["lastMoney"] == 92000
    assert len(ch["sessions"]) == 2
    assert len(ch["levelHistory"]) == 2
    assert len(ch["zoneSessions"]) == 2
    assert len(ch["questEvents"]) == 2
    assert len(ch["deathRecords"]) == 2
    assert len(ch["goldLedger"]) == 2
    assert len(ch["milestones"]) == 2
    assert len(ch["flightRecords"]) == 2
    assert len(ch["gearHistory"]) == 2
    assert set(ch["partyTime"].keys()) == {"老王", "阿强"}
    assert set(ch["summary"]["bossFirstKills"].keys()) == {"范克里夫", "阿鲁高"}
    assert ch["armorySnapshot"]["weaponCollected"] == 15
    # Legacy Westfall upgraded from 12/14 -> 14/14 completed
    westfall = [x for x in ch["legacySnapshot"] if x["id"] == 802][0]
    assert westfall["completed"] is True and westfall["missing"] == []

    # Strictly idempotent: merging again yields identical counts
    merged2 = merge_saved_variables_dicts([merged, mac, win])
    assert merged2 == merged

    # Lua serialization round-trip + luajit compile validation
    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    out_lua = tmp_path / "ForeverTale.lua"
    out_lua.write_text(lua_text, encoding="utf-8")

    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    assert len(reparsed["characters"]["Player-Forever-100"]["milestones"]) == 2
    assert reparsed["characters"]["Player-Forever-100"]["gearCatalog"][5191]["equippedSec"] == 7200

    if shutil.which("luajit"):
        proc = subprocess.run(["luajit", "-bl", str(out_lua)], capture_output=True, text=True)
        assert proc.returncode == 0, proc.stderr


def test_end_to_end_private_git_two_pc_sync(tmp_path: Path) -> None:
    # Create a bare remote repo simulating a private GitHub repo
    remote = tmp_path / "remote.git"
    subprocess.run(["git", "init", "--bare", str(remote)], check=True, capture_output=True)

    mac_repo = tmp_path / "mac_sync"
    win_repo = tmp_path / "win_sync"
    subprocess.run(["git", "clone", str(remote), str(mac_repo)], check=True, capture_output=True)
    subprocess.run(["git", "clone", str(remote), str(win_repo)], check=True, capture_output=True)
    for r in (mac_repo, win_repo):
        subprocess.run(["git", "-C", str(r), "config", "user.name", "Tester"], check=True)
        subprocess.run(["git", "-C", str(r), "config", "user.email", "tester@example.com"], check=True)

    mac_lua = tmp_path / "mac_wtf" / "ForeverTale.lua"
    win_lua = tmp_path / "win_wtf" / "ForeverTale.lua"
    mac_lua.parent.mkdir(parents=True)
    win_lua.parent.mkdir(parents=True)
    mac_lua.write_text(dump_saved_variables(_sample_mac_db()), encoding="utf-8")
    win_lua.write_text(dump_saved_variables(_sample_win_db()), encoding="utf-8")

    # 1. Mac pushes its snapshot
    r1 = sync_multi_pc(sync_dir=mac_repo, lua_path=mac_lua, device_name="macbook", use_git=True, force_while_running=True, db_path=tmp_path / "mac.db")
    assert r1["git_pushed"] is True
    assert r1["wrote_back"] is True

    # 2. Win pulls Mac's snapshot, merges with Win's offline play, writes back to Win WTF, and pushes
    r2 = sync_multi_pc(sync_dir=win_repo, lua_path=win_lua, device_name="desktop-win", use_git=True, force_while_running=True, db_path=tmp_path / "win.db")
    assert r2["git_pushed"] is True
    win_merged = load_db_from_lua_file(win_lua)
    assert win_merged is not None
    assert len(win_merged["characters"]["Player-Forever-100"]["milestones"]) == 2

    # 3. Mac pulls Win's snapshot and gets both devices' data written back cleanly
    r3 = sync_multi_pc(sync_dir=mac_repo, lua_path=mac_lua, device_name="macbook", use_git=True, force_while_running=True, db_path=tmp_path / "mac.db")
    assert r3["wrote_back"] is True
    mac_merged = load_db_from_lua_file(mac_lua)
    assert mac_merged is not None
    assert len(mac_merged["characters"]["Player-Forever-100"]["milestones"]) == 2
    assert mac_merged["characters"]["Player-Forever-100"]["summary"]["currentLevel"] == 27
    # Backup file created automatically
    assert mac_lua.with_suffix(".lua.bak").exists()
    assert r3["rolling_backup"] and Path(r3["rolling_backup"]).exists()


def test_v15_fields_lossless_merge_and_old_vs_new_snapshot_preservation(tmp_path: Path) -> None:
    """Ensure v1.2.6-v1.5.0 fields and sub-fields survive merging with legacy v0.9.0 snapshots."""
    # Legacy v0.9.0 snapshot (lacks levelSnapshots, stampTiers, charSheet, originType, isZoneExplore, etc.)
    legacy_old = _sample_mac_db()
    legacy_old["characters"]["Player-Forever-100"]["deathRecords"][0] = {
        "id": 1,
        "diedAt": 1795901500,
        "level": 26,
        "mapId": 1433,
        "zone": "赤脊山",
        "killerName": "黑石勇士",
    }

    # Modern v1.5.0 snapshot on PC-A (has Lv.1 single-entry list edge case, Lv.30 live snapshot, outfits, stamps, etc.)
    v15_a = _sample_win_db()
    v15_a["schemaVersion"] = 7
    v15_a["addonVersion"] = "1.5.0"
    v15_a["savedOutfits"] = [
        {
            "id": "outfit_100_1111",
            "name": "血色十字军战甲",
            "createdAt": 1796000000,
            "updatedAt": 1796000100,
            "classToken": "WARRIOR",
            "slots": {
                1: {"slotId": 1, "itemId": 7719, "name": "赫洛德的头盔", "quality": 3, "isCollected": True},
                16: {"slotId": 16, "itemId": 7717, "name": "破坏者", "quality": 3, "isCollected": True},
            },
        }
    ]
    v15_a["auditReport"] = {"auditedAt": 1796000200, "addonVersion": "1.5.0", "client": {"flavor": "forever"}}
    v15_a["futureAccountVault"] = {"pinCount": 3, "tags": {"a": 1}}

    ch_a = v15_a["characters"]["Player-Forever-100"]
    # Same death event as legacy_old, enriched with v1.5 map coordinates
    ch_a["deathRecords"].append(
        {
            "id": 2,
            "diedAt": 1795901500,
            "level": 26,
            "mapId": 1433,
            "zone": "赤脊山",
            "subzone": "止水湖",
            "x": 0.4215,
            "y": 0.6182,
            "inInstance": False,
            "killerName": "黑石勇士",
        }
    )
    ch_a["goldLedger"].append(
        {
            "id": 2,
            "recordedAt": 1795902000,
            "level": 26,
            "category": "quest",
            "zone": "赤脊山",
            "deltaCopper": 5000,
            "balanceCopper": 70000,
            "questId": 128,
            "questTitle": "悬赏：黑石氏族",
            "xpReward": 2100,
        }
    )
    ch_a["gearCatalog"][5191]["originType"] = "loot"
    ch_a["gearCatalog"][5191]["originZone"] = "死亡矿井"
    ch_a["gearCatalog"][5191]["itemLevel"] = 24
    ch_a["legacySnapshot"] = [
        {
            "id": 780,
            "name": "探索赤脊山",
            "completed": True,
            "cur": 10,
            "max": 10,
            "pct": 100,
            "missing": [],
            "doneNames": ["湖畔镇", "石堡要塞"],
            "isExplore": True,
            "isZoneExplore": True,
            "isLegacyPoint": False,
            "points": 10,
            "zoneKey": "赤脊山",
        }
    ]
    ch_a["partyTime"]["老王"] = {
        "name": "老王",
        "guid": "Player-Forever-200",
        "className": "牧师",
        "classToken": "PRIEST",
        "level": 28,
        "seconds": 3600,
        "firstSeen": 1795890000,
        "lastSeen": 1795960000,
        "lastAt": 1795960000,
        "lastZone": "暴风城监狱",
        "dungeonRuns": 1,
        "bossKillsTogether": 2,
        "lastDungeon": "暴风城监狱",
        "lastDungeonAt": 1795959000,
        "lastDungeonKind": "party",
        "note": "靠谱奶妈",
        "runs": [
            {
                "dungeon": "暴风城监狱",
                "instanceId": 34,
                "kind": "party",
                "at": 1795959000,
                "seconds": 1200,
                "bosses": 2,
                "bossNames": ["巴基尔·斯瑞德", "卡姆·深怒"],
                "myLevel": 27,
            }
        ],
    }
    ch_a["levelSnapshots"] = {
        1: {
            "level": 1,
            "ts": 1795800100,
            "zone": "艾尔文森林",
            "slotCount": 1,
            "source": "live",
            "qualityCounts": {0: 0, 1: 1, 2: 0, 3: 0, 4: 0, 5: 0},
            "slots": {16: {"slotId": 16, "itemId": 25, "name": "破损的短剑", "quality": 1, "ilvl": 2}},
        },
        30: {
            "level": 30,
            "ts": 1796000000,
            "zone": "湿地",
            "avgIlvl": 28.5,
            "slotCount": 2,
            "source": "live",
            "qualityCounts": {0: 0, 1: 0, 2: 1, 3: 1, 4: 0, 5: 0},
            "slots": {
                1: {"slotId": 1, "itemId": 7719, "name": "赫洛德的头盔", "quality": 3, "ilvl": 34},
                16: {"slotId": 16, "itemId": 5191, "name": "残酷倒钩", "quality": 3, "ilvl": 24},
            },
        },
    }
    ch_a["stampTiers"] = {"mob_slayer": 2, "gold_wealth": 1}
    ch_a["equippedStamps"] = ["mob_slayer", "gold_wealth"]
    ch_a["charSheet"] = {
        "updatedAt": 1796000050,
        "avgItemLevel": 28.5,
        "equipment": [{"slotId": 16, "itemId": 5191, "name": "残酷倒钩"}],
        "bags": {"free": 24, "total": 60},
        "lockouts": [],
    }
    ch_a["recentLootOrigins"] = {5191: {"zone": "死亡矿井", "level": 19, "at": 1795850000}}
    ch_a["futureTelemetry"] = {"customMetric": 42, "nested": {"fromA": True}}

    # Second v1.5.0 snapshot on PC-B (different level snapshot, another outfit, second dungeon run, higher stamp tier)
    v15_b = {
        "schemaVersion": 7,
        "addonVersion": "1.5.0",
        "settings": {"hudMode": "card", "alertRivalRadar": True},
        "savedOutfits": [
            {
                "id": "outfit_100_1111",
                "name": "血色十字军战甲（升级版）",
                "createdAt": 1796000000,
                "updatedAt": 1796100000,
                "classToken": "WARRIOR",
                "slots": {
                    1: {"slotId": 1, "itemId": 7719, "name": "赫洛德的头盔", "quality": 3, "isCollected": True},
                    3: {"slotId": 3, "itemId": 7718, "name": "赫洛德的护肩", "quality": 3, "isCollected": True},
                    16: {"slotId": 16, "itemId": 7717, "name": "破坏者", "quality": 3, "isCollected": True},
                },
            },
            {
                "id": "outfit_200_2222",
                "name": "暴风城卫兵套装",
                "createdAt": 1796050000,
                "updatedAt": 1796050000,
                "classToken": "WARRIOR",
                "slots": {1: {"slotId": 1, "itemId": 2955, "name": "暴风城头盔", "quality": 2}},
            },
        ],
        "futureAccountVault": {"tags": {"b": 2}},
        "characters": {
            "Player-Forever-100": {
                "meta": {"charGuid": "Player-Forever-100", "name": "陌上猛虎", "realm": "无限服", "createdAt": 1795800000},
                "summary": {"currentLevel": 31, "totalPlayedSec": 230000, "levelPlayedSec": 1800, "lastMoney": 125000},
                "gearCatalog": {
                    5191: {"itemId": 5191, "name": "残酷倒钩", "originType": "baseline", "equippedSec": 8000, "killsWith": 35}
                },
                "partyTime": {
                    "老王": {
                        "name": "老王",
                        "className": "牧师",
                        "classToken": "PRIEST",
                        "seconds": 4800,
                        "firstSeen": 1795890000,
                        "lastSeen": 1796100000,
                        "lastAt": 1796100000,
                        "dungeonRuns": 1,
                        "bossKillsTogether": 3,
                        "lastDungeon": "血色修道院",
                        "lastDungeonAt": 1796099000,
                        "lastDungeonKind": "party",
                        "note": "",
                        "runs": [
                            {
                                "dungeon": "血色修道院",
                                "instanceId": 189,
                                "kind": "party",
                                "at": 1796099000,
                                "seconds": 1500,
                                "bosses": 3,
                                "bossNames": ["赫洛德"],
                                "myLevel": 31,
                            }
                        ],
                    }
                },
                "levelSnapshots": {
                    # Backfill for Lv.30 should NEVER overwrite PC-A's live Lv.30 snapshot
                    30: {"level": 30, "ts": 1796099999, "source": "backfill", "slotCount": 1, "slots": {}},
                    # New Lv.31 live snapshot on PC-B
                    31: {
                        "level": 31,
                        "ts": 1796100000,
                        "zone": "血色修道院",
                        "avgIlvl": 31.2,
                        "slotCount": 1,
                        "source": "live",
                        "slots": {16: {"slotId": 16, "itemId": 7717, "name": "破坏者", "quality": 3, "ilvl": 39}},
                    },
                },
                "stampTiers": {"mob_slayer": 3, "zone_walker": 2},
                "charSheet": {
                    "updatedAt": 1796100050,
                    "avgItemLevel": 31.2,
                    "equipment": [{"slotId": 16, "itemId": 7717, "name": "破坏者"}],
                    "bags": {"free": 18, "total": 60},
                    "lockouts": [],
                },
                "recentLootOrigins": {7717: {"zone": "血色修道院", "level": 31, "at": 1796098000}},
                "futureTelemetry": {"nested": {"fromB": True}},
            }
        },
    }

    merged = merge_saved_variables_dicts([legacy_old, v15_a, v15_b])
    ch = merged["characters"]["Player-Forever-100"]

    # 1. levelSnapshots: Lv.1, Lv.30 (live beat backfill!), Lv.31 all preserved
    assert sorted(ch["levelSnapshots"].keys()) == [1, 30, 31]
    assert ch["levelSnapshots"][30]["source"] == "live"
    assert ch["levelSnapshots"][30]["slots"][16]["itemId"] == 5191
    assert ch["levelSnapshots"][31]["slots"][16]["itemId"] == 7717

    # 2. savedOutfits: union of both outfits, updated outfit_100_1111 won with 3 slots
    assert len(merged["savedOutfits"]) == 2
    by_oid = {o["id"]: o for o in merged["savedOutfits"]}
    assert by_oid["outfit_100_1111"]["name"] == "血色十字军战甲（升级版）"
    assert sorted(by_oid["outfit_100_1111"]["slots"].keys()) == [1, 3, 16]
    assert 1 in by_oid["outfit_200_2222"]["slots"]

    # 3. stampTiers monotonic max & equippedStamps preserved even though PC-B omitted equippedStamps
    assert ch["stampTiers"] == {"mob_slayer": 3, "gold_wealth": 1, "zone_walker": 2}
    assert ch["equippedStamps"] == ["mob_slayer", "gold_wealth"]

    # 4. charSheet latest wins, recentLootOrigins unioned, auditReport preserved
    assert ch["charSheet"]["avgItemLevel"] == 31.2
    assert set(ch["recentLootOrigins"].keys()) == {5191, 7717}
    assert merged["auditReport"]["auditedAt"] == 1796000200

    # 5. Sub-field preservation against legacy v0.9.0 snapshot
    assert ch["gearCatalog"][5191]["originType"] == "loot"  # loot beats baseline
    assert ch["gearCatalog"][5191]["originZone"] == "死亡矿井"
    assert ch["gearCatalog"][5191]["itemLevel"] == 24
    redridge = [x for x in ch["legacySnapshot"] if x["id"] == 780][0]
    assert redridge["isZoneExplore"] is True
    assert redridge["points"] == 10
    assert redridge["zoneKey"] == "赤脊山"
    death_match = [d for d in ch["deathRecords"] if d["diedAt"] == 1795901500][0]
    assert death_match["x"] == 0.4215 and death_match["subzone"] == "止水湖"
    gold_match = [g for g in ch["goldLedger"] if g["recordedAt"] == 1795902000][0]
    assert gold_match["questId"] == 128 and gold_match["xpReward"] == 2100

    # 6. partyTime v1.4.0 deep merge (runs union, bosses sum, non-empty note preserved)
    ally = ch["partyTime"]["老王"]
    assert ally["classToken"] == "PRIEST"
    assert ally["note"] == "靠谱奶妈"
    assert ally["dungeonRuns"] == 2
    assert ally["bossKillsTogether"] == 5
    assert len(ally["runs"]) == 2
    assert ally["lastDungeon"] == "血色修道院"

    # 7. Forward-compatible unknown-key pass-through (account + character)
    assert merged["futureAccountVault"] == {"pinCount": 3, "tags": {"a": 1, "b": 2}}
    assert ch["futureTelemetry"] == {"customMetric": 42, "nested": {"fromA": True, "fromB": True}}

    # 8. Strict idempotency + Lua round-trip (including single-entry [1] Lua table parsing edge case)
    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    out_lua = tmp_path / "ForeverTale_v15.lua"
    out_lua.write_text(lua_text, encoding="utf-8")
    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    merged_again = merge_saved_variables_dicts([reparsed, legacy_old, v15_a, v15_b])
    assert merged_again == merged

    if shutil.which("luajit"):
        proc = subprocess.run(["luajit", "-bl", str(out_lua)], capture_output=True, text=True)
        assert proc.returncode == 0, proc.stderr


def test_rolling_backups_survive_multiple_sync_rounds_and_stay_out_of_git(tmp_path: Path) -> None:
    """Multiple consecutive sync rounds must preserve every pre-sync original without dirtying Git."""
    remote = tmp_path / "remote.git"
    subprocess.run(["git", "init", "--bare", str(remote)], check=True, capture_output=True)
    repo = tmp_path / "sync_repo"
    subprocess.run(["git", "clone", str(remote), str(repo)], check=True, capture_output=True)
    subprocess.run(["git", "-C", str(repo), "config", "user.name", "Tester"], check=True)
    subprocess.run(["git", "-C", str(repo), "config", "user.email", "tester@example.com"], check=True)

    wtf_lua = tmp_path / "wtf" / "ForeverTale.lua"
    wtf_lua.parent.mkdir(parents=True)
    original_db = _sample_mac_db()
    original_db["characters"]["Player-Forever-100"]["levelSnapshots"] = {
        30: {"level": 30, "ts": 1796000000, "source": "live", "slotCount": 1, "slots": {16: {"slotId": 16, "itemId": 5191}}}
    }
    original_text = dump_saved_variables(original_db)
    wtf_lua.write_text(original_text, encoding="utf-8")

    # Run 3 consecutive sync rounds:
    # - Round 1 captures raw original pre-sync backup and writes merged back to WTF
    # - Round 2 writes a SECOND rolling backup WITHOUT clobbering Round 1's original backup!
    # - Round 3 verifies steady-state no-op (git_pushed=False even with backups/ present) & max_backups=2 pruning
    r1 = sync_multi_pc(sync_dir=repo, lua_path=wtf_lua, device_name="mac-test", use_git=True, force_while_running=True, db_path=tmp_path / "t.db", max_backups=5)
    r2 = sync_multi_pc(sync_dir=repo, lua_path=wtf_lua, device_name="mac-test", use_git=True, force_while_running=True, db_path=tmp_path / "t.db", max_backups=5)

    assert r1["git_pushed"] is True
    assert Path(r1["rolling_backup"]).exists()
    assert Path(r2["rolling_backup"]).exists()
    assert r1["rolling_backup"] != r2["rolling_backup"]
    # Even after Round 2 overwrote .lua.bak, Round 1's rolling backup STILL holds the exact untouched original!
    assert Path(r1["rolling_backup"]).read_text(encoding="utf-8") == original_text

    r3 = sync_multi_pc(sync_dir=repo, lua_path=wtf_lua, device_name="mac-test", use_git=True, force_while_running=True, db_path=tmp_path / "t.db", max_backups=2)
    assert r3["git_pushed"] is False  # Steady-state no-op; backups/ must NOT break git status

    dev_backup_dir = repo / "backups" / "mac-test"
    backups = sorted(dev_backup_dir.glob("ForeverTale-*.lua"))
    assert len(backups) == 2  # Pruned to max_backups=2

    # Verify current WTF still has levelSnapshots intact after 3 consecutive rounds
    final_db = load_db_from_lua_file(wtf_lua)
    assert final_db is not None
    assert 30 in final_db["characters"]["Player-Forever-100"]["levelSnapshots"]

    # Ensure git working tree is completely clean (backups/ excluded locally)
    st = subprocess.run(["git", "-C", str(repo), "status", "--porcelain"], capture_output=True, text=True, check=True)
    assert st.stdout.strip() == ""


def test_one_life_monotonic_crdt_merge_and_hall_persistence(tmp_path: Path) -> None:
    """One-Life CRDT rules: death is irreversible, violations cannot be erased, close calls deduplicate, Hall survives deletion."""
    pc_alive_newer = _sample_mac_db()
    pc_alive_newer["characters"]["Player-Forever-100"]["sessions"].append(
        {
            "sessionId": "later-alive",
            "loginAt": 1797005000,
            "logoutAt": 1797009000,
            "activeSeconds": 4000,
            "afkSeconds": 0,
            "xpGained": 5000,
            "copperDelta": 1000,
            "startLevel": 24,
            "endLevel": 24,
        }
    )
    pc_alive_newer["characters"]["Player-Forever-100"]["oneLife"] = {
        "enabled": True,
        "status": "alive",
        "trustTier": "gold",
        "generation": 1,
        "oathText": "不达 60 誓不回头",
        "enrolledAt": 1796000000,
        "enrolledLevel": 1,
        "trackedSecSinceEnroll": 72000,
        "serverVerifiedAt": 1797008000,
        "affixes": {"noAH": True, "noTrade": True, "noMail": False, "soloMode": "dungeon_only"},
        "affixViolations": [],
        "closeCalls": [
            {"id": 1, "at": 1796500000, "level": 18, "minHpPct": 9.4, "zone": "西部荒野", "mob": "迪菲亚掠夺者", "miracle": False},
            {"id": 2, "at": 1796900000, "level": 24, "minHpPct": 3.8, "zone": "暮色森林", "mob": "缝合怪", "miracle": True},
        ],
        "milestones": {10: {"at": 1796100000, "playedSec": 14400, "zone": "艾尔文森林"}},
    }
    pc_alive_newer["oneLifeHall"] = {
        "Player-Forever-OLD": {
            "charGuid": "Player-Forever-OLD",
            "name": "铁蛋",
            "status": "fallen",
            "generation": 1,
            "maxLevel": 22,
            "survivedPlayedSec": 64800,
            "kills": 900,
            "quests": 120,
            "closeCallCount": 2,
            "deathInfo": {"at": 1795000000, "zone": "赤脊山", "cause": "倒在黑石兽人手下", "epitaph": "初出茅庐"},
        }
    }

    pc_fallen_older_ts = _sample_win_db()
    pc_fallen_older_ts["characters"]["Player-Forever-100"]["oneLife"] = {
        "enabled": True,
        "status": "fallen",
        "trustTier": "gold",
        "generation": 1,
        "oathText": "不达 60 誓不回头",
        "enrolledAt": 1796000000,
        "enrolledLevel": 1,
        "trackedSecSinceEnroll": 65000,
        "serverVerifiedAt": 1796800000,
        "affixes": {"noAH": True, "noTrade": True, "noMail": False, "soloMode": "dungeon_only"},
        "affixViolations": [
            {"affix": "noAH", "at": 1796700000, "level": 21, "reason": "server_ah_stat", "detail": "拍卖行成交"}
        ],
        "closeCalls": [
            {"id": 1, "at": 1796500000, "level": 18, "minHpPct": 9.4, "zone": "西部荒野", "mob": "迪菲亚掠夺者", "miracle": False},
            {"id": 2, "at": 1796850000, "level": 23, "minHpPct": 12.0, "zone": "赤脊山", "mob": "黑石暗影法师", "miracle": False},
        ],
        "milestones": {
            10: {"at": 1796100000, "playedSec": 14400, "zone": "艾尔文森林"},
            20: {"at": 1796600000, "playedSec": 50000, "zone": "西部荒野"},
        },
        "fallen": {
            "at": 1796990000,
            "level": 25,
            "playedSec": 75000,
            "zone": "暮色森林",
            "cause": "与 缝合怪（精英） 激战后力竭陨落",
            "lastWords": "快跑！",
            "epitaph": "来世再战",
        },
    }
    pc_fallen_older_ts["oneLifeHall"] = {
        "Player-Forever-100": {
            "charGuid": "Player-Forever-100",
            "name": "艾拉",
            "status": "fallen",
            "generation": 1,
            "maxLevel": 25,
            "survivedPlayedSec": 75000,
            "kills": 1100,
            "quests": 160,
            "closeCallCount": 2,
            "deathInfo": {"at": 1796990000, "zone": "暮色森林", "cause": "缝合怪", "epitaph": "来世再战"},
            "finalGearSnapshot": {
                "level": 25,
                "ts": 1796990000,
                "source": "live",
                "slotCount": 1,
                "slots": {16: {"slotId": 16, "itemId": 5191, "name": "残酷倒钩", "quality": 3}},
            },
        }
    }

    merged = merge_saved_variables_dicts([pc_alive_newer, pc_fallen_older_ts])
    ol = merged["characters"]["Player-Forever-100"]["oneLife"]

    # 1. Death is strictly irreversible even if the alive copy had a newer session timestamp
    assert ol["status"] == "fallen"
    assert ol["fallen"]["zone"] == "暮色森林"
    assert ol["fallen"]["epitaph"] == "来世再战"

    # 2. Affix violation cannot be wiped by syncing an older clean PC
    assert len(ol["affixViolations"]) == 1
    assert ol["affixViolations"][0]["affix"] == "noAH"

    # 3. Close calls deduplicated across devices (3 unique out of 4 raw) and milestones unioned
    assert len(ol["closeCalls"]) == 3
    assert [c["id"] for c in ol["closeCalls"]] == [1, 2, 3]
    assert sorted(ol["milestones"].keys()) == [10, 20]
    assert ol["trackedSecSinceEnroll"] == 72000

    # 4. Hall of the Fallen preserves BOTH deleted old hero and newly fallen hero with final gear snapshot
    hall = merged["oneLifeHall"]
    assert set(hall.keys()) == {"Player-Forever-OLD", "Player-Forever-100"}
    assert hall["Player-Forever-OLD"]["deathInfo"]["epitaph"] == "初出茅庐"
    assert 16 in hall["Player-Forever-100"]["finalGearSnapshot"]["slots"]

    # 5. Strict idempotency + Lua round-trip
    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    merged_again = merge_saved_variables_dicts([reparsed, pc_alive_newer, pc_fallen_older_ts])
    assert merged_again == merged

