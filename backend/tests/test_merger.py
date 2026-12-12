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


def test_schema_v8_account_heritage_short_gold_and_rollups_merge(tmp_path: Path) -> None:
    """Verify Schema v8 lossless CRDT merge + v7<->v8 cross-version compatibility & idempotency."""
    # Device A: legacy Schema v7 with long-key goldLedger & per-char legacySnapshot (higher progress on #9001)
    dev_a_v7 = {
        "schemaVersion": 7,
        "addonVersion": "1.6.2",
        "settings": {"hudMode": "card"},
        "characters": {
            "Player-Forever-800": {
                "meta": {"charGuid": "Player-Forever-800", "name": "苍穹行者", "realm": "无限服", "createdAt": 1795000000},
                "summary": {
                    "currentLevel": 42,
                    "totalPlayedSec": 300000,
                    "levelPlayedSec": 6000,
                    "lastMoney": 250000,
                },
                "zoneSessions": [
                    {"id": 1, "sessionId": "s-a", "level": 42, "mapId": 1446, "zone": "塔纳利斯", "enteredAt": 1796200000, "leftAt": 1796203600, "activeSeconds": 3600}
                ],
                "goldLedger": [
                    {
                        "id": 1,
                        "recordedAt": 1796201000,
                        "deltaCopper": 12000,
                        "balanceCopper": 250000,
                        "category": "quest",
                        "zone": "塔纳利斯",
                        "level": 42,
                        "questId": 1690,
                    }
                ],
                "legacySnapshot": [
                    {
                        "id": 9001,
                        "name": "艾泽拉斯百战老兵",
                        "catName": "职业传承",
                        "isLegacyPoint": True,
                        "isZoneExplore": False,
                        "completed": True,
                        "cur": 60,
                        "max": 60,
                        "pct": 100,
                        "earnedDate": "2026-12-01",
                    }
                ],
            }
        },
    }

    # Device B: Schema v8 with top-level accountHeritage, short-key & verbose goldLedger, rolledUpGold, zoneTimeTotals, exploreState
    dev_b_v8 = {
        "schemaVersion": 8,
        "addonVersion": "1.7.0",
        "settings": {"hudMode": "card", "navWorldPins": True},
        "accountHeritage": {
            9001: {"id": 9001, "name": "艾泽拉斯百战老兵", "catId": 10, "isLegacyPoint": True, "cur": 42, "max": 60, "completed": False},
            9002: {"id": 9002, "name": "金币大亨", "catId": 11, "isLegacyPoint": True, "cur": 1000, "max": 1000, "completed": True},
        },
        "characters": {
            "Player-Forever-800": {
                "meta": {"charGuid": "Player-Forever-800", "name": "苍穹行者", "realm": "无限服", "createdAt": 1795000000},
                "summary": {
                    "currentLevel": 44,
                    "totalPlayedSec": 330000,
                    "levelPlayedSec": 4500,
                    "lastMoney": 295000,
                    "zoneTimeTotals": {"艾尔文森林": 14400, "西部荒野": 18000},
                },
                "exploreState": {
                    778: {"id": 778, "zoneKey": "暮色森林", "name": "探索暮色森林", "cur": 9, "max": 11, "completed": False, "missing": ["乌鸦岭墓地", "黎明森林"]},
                },
                "rolledUpGold": {
                    "count": 420,
                    "cutoffTs": 1796100000,
                    "totalIncome": 800000,
                    "totalExpense": 300000,
                    "byCategory": {
                        "quest": {"income": 500000, "expense": 0, "count": 210},
                        "repair": {"income": 0, "expense": 120000, "count": 90},
                    },
                    "byLevel": {
                        20: {"income": 150000, "expense": 40000, "count": 60},
                    },
                    "topExpenses": [
                        {"t": 1795500000, "d": -900000, "c": "mount", "z": "暴风城", "l": 40},
                    ],
                },
                "goldLedger": [
                    # Same semantic event as Device A's long-key row -> MUST deduplicate!
                    {"t": 1796201000, "d": 12000, "c": "quest", "z": "塔纳利斯", "l": 42},
                    # New short-key event
                    {"t": 1796250000, "d": -3500, "c": "repair", "z": "塔纳利斯", "l": 44},
                    # New v8 verbose-key event
                    {"ts": 1796260000, "delta": 48500, "category": "ah", "zone": "暴风城", "level": 44},
                ],
            }
        },
    }

    # Device C: newer Schema v8 with progressed exploreState, expanded rollups, and new accountHeritage point
    dev_c_v8 = {
        "schemaVersion": 8,
        "addonVersion": "1.7.0",
        "settings": {"hudMode": "card", "navWorldPins": True},
        "accountHeritage": {
            9002: {"id": 9002, "name": "金币大亨", "catId": 11, "isLegacyPoint": True, "cur": 1000, "max": 1000, "completed": True},
            9003: {"id": 9003, "name": "地下城征服者", "catId": 12, "isLegacyPoint": True, "cur": 15, "max": 20, "completed": False},
        },
        "characters": {
            "Player-Forever-800": {
                "meta": {"charGuid": "Player-Forever-800", "name": "苍穹行者", "realm": "无限服", "createdAt": 1795000000},
                "summary": {
                    "currentLevel": 45,
                    "totalPlayedSec": 350000,
                    "levelPlayedSec": 1200,
                    "lastMoney": 320000,
                    "zoneTimeTotals": {"艾尔文森林": 14400, "西部荒野": 21600, "荆棘谷": 25200},
                },
                "exploreState": {
                    778: {"id": 778, "zoneKey": "暮色森林", "name": "探索暮色森林", "cur": 11, "max": 11, "completed": True, "missing": []},
                },
                "rolledUpGold": {
                    "count": 460,
                    "cutoffTs": 1796150000,
                    "totalIncome": 880000,
                    "totalExpense": 340000,
                    "byCategory": {
                        "quest": {"income": 560000, "expense": 0, "count": 235},
                        "repair": {"income": 0, "expense": 150000, "count": 105},
                    },
                    "topExpenses": [
                        {"t": 1795500000, "d": -900000, "c": "mount", "z": "暴风城", "l": 40},
                        {"t": 1796120000, "d": -180000, "c": "ah", "z": "暴风城", "l": 44},
                    ],
                },
                "goldLedger": [
                    {"t": 1796300000, "d": 25000, "c": "quest", "z": "菲拉斯", "l": 45},
                ],
            }
        },
    }

    merged = merge_saved_variables_dicts([dev_a_v7, dev_b_v8, dev_c_v8])
    assert merged["schemaVersion"] == 8

    # Top-level accountHeritage merged all 3 points & absorbed Device A's v7 completion of #9001
    ah = merged["accountHeritage"]
    assert set(ah.keys()) == {9001, 9002, 9003}
    assert ah[9001]["completed"] is True and ah[9001]["cur"] == 60
    assert ah[9002]["completed"] is True
    assert ah[9003]["cur"] == 15

    ch = merged["characters"]["Player-Forever-800"]
    # goldLedger: 4 distinct events (12000 quest deduped across v7 long & v8 short!), sorted ascending by ts
    assert len(ch["goldLedger"]) == 4
    ts_order = [r.get("recordedAt") or r.get("ts") or r.get("t") for r in ch["goldLedger"]]
    assert ts_order == [1796201000, 1796250000, 1796260000, 1796300000]
    # Deduped event kept short-key style from newer v8 AND carried over Device A's extra questId metadata
    assert ch["goldLedger"][0]["questId"] == 1690
    assert ch["goldLedger"][0]["b"] == 250000

    # rolledUpGold monotonic maxima + deduped topExpenses
    rg = ch["rolledUpGold"]
    assert rg["count"] == 460
    assert rg["byCategory"]["quest"]["income"] == 560000
    assert rg["byCategory"]["repair"]["expense"] == 150000
    assert rg["byLevel"][20]["income"] == 150000
    assert len(rg["topExpenses"]) == 2

    # summary.zoneTimeTotals monotonic maxima
    zt = ch["summary"]["zoneTimeTotals"]
    assert zt == {"艾尔文森林": 14400, "西部荒野": 21600, "荆棘谷": 25200}

    # exploreState upgraded to completed
    assert ch["exploreState"][778]["completed"] is True
    assert ch["exploreState"][778]["missing"] == []

    # Lua serialization round-trip + strict idempotency + luajit compile
    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    out_lua = tmp_path / "ForeverTale_v8.lua"
    out_lua.write_text(lua_text, encoding="utf-8")
    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    merged_again = merge_saved_variables_dicts([reparsed, dev_a_v7, dev_b_v8, dev_c_v8])
    assert merged_again == merged

    if shutil.which("luajit"):
        proc = subprocess.run(["luajit", "-bl", str(out_lua)], capture_output=True, text=True)
        assert proc.returncode == 0, proc.stderr


def test_schema_v8_account_heritage_wrapper_shape() -> None:
    """Wrapper-dict accountHeritage ({updatedAt, items=[...]}) merges monotonically & keeps shape."""
    d1 = {
        "schemaVersion": 8,
        "accountHeritage": {
            "updatedAt": 1796100000,
            "items": [
                {"id": 9100, "name": "传承挑战A", "cur": 3, "max": 10, "completed": False},
            ],
        },
        "characters": {},
    }
    d2 = {
        "schemaVersion": 8,
        "accountHeritage": {
            "updatedAt": 1796200000,
            "items": [
                {"id": 9100, "name": "传承挑战A", "cur": 10, "max": 10, "completed": True},
                {"id": 9101, "name": "传承挑战B", "cur": 2, "max": 5, "completed": False},
            ],
        },
        "characters": {},
    }
    merged = merge_saved_variables_dicts([d1, d2])
    assert merged["accountHeritage"]["updatedAt"] == 1796200000
    items = merged["accountHeritage"]["items"]
    assert len(items) == 2
    assert items[0]["id"] == 9100 and items[0]["completed"] is True
    assert items[1]["id"] == 9101 and items[1]["cur"] == 2


def test_schema_v8_compact_perf_core_layout_merge_and_cat_remap(tmp_path: Path) -> None:
    """Verify lossless CRDT merge for perf-core's compact v8 layout including accountHeritageCats remapping."""
    pc_a = {
        "schemaVersion": 8,
        "addonVersion": "1.7.0",
        "accountHeritageCats": ["东部王国", "工程学"],
        "accountHeritage": {
            802: {"n": "探索西部荒野", "c": 1, "max": 4, "ze": True, "cr": "哨兵岭|月溪镇|萨丁农场|西部荒野灯塔"},
            62023: {"n": "专家级工程学", "c": 2, "max": 300, "cur": 225},
        },
        "characters": {
            "Player-Compact-1": {
                "meta": {"charGuid": "Player-Compact-1", "name": "铁血", "realm": "无限服", "createdAt": 1795800000},
                "summary": {
                    "currentLevel": 30,
                    "totalPlayedSec": 100000,
                    "levelPlayedSec": 2000,
                    "lastMoney": 90000,
                    "rolledUpSessions": {"count": 10, "activeSeconds": 40000, "afkSeconds": 500},
                    "rolledUpGold": {
                        "count": 420,
                        "totalIn": 100000,
                        "totalOut": 60000,
                        "maxSingleExpense": 50220,
                        "byCat": {"trainer": {"inc": 0, "exp": 60000, "net": -60000, "cnt": 2}},
                        "topExpenses": [{"t": 1796131202, "a": 50220, "l": 28, "c": "trainer", "z": "暴风城"}],
                    },
                    "zoneTimeTotals": {
                        "m:1436": {"m": 1436, "z": "西部荒野", "s": 5400, "v": 4, "lo": 12, "hi": 18, "a": 1795810000, "b": 1795850000},
                    },
                },
                "exploreState": {802: "2:1,2"},
                "zoneSessions": [{"m": 1433, "z": "赤脊山", "l": 25, "s": 3000, "a": 1795900000, "b": 1795903000, "v": 2}],
                "questEvents": [{"q": 19, "n": "萨瑞尔祖恩", "l": 25, "z": "赤脊山", "t": 1795902000, "x": 2550}],
                "deathRecords": [{"l": 25, "m": 1433, "z": "赤脊山", "t": 1795901500, "k": "黑石哨兵", "sp": "重击"}],
                "flightRecords": [{"l": 26, "s": 1795945655, "e": 1795946462, "d": 807, "fm": 1433, "fz": "赤脊山", "tm": 1453, "tz": "暴风城", "c": 150}],
                "milestones": [{"l": 26, "t": 1795927277, "ty": "level_up", "n": "晋升 Lv.26", "m": 1433, "z": "赤脊山"}],
                "partyTime": {"老牧师": {"s": 3600, "l": 1795950000, "f": 1795900000, "c": "牧师", "ct": "PRIEST", "lv": 26, "z": "赤脊山"}},
                "gearCatalog": {2854: {"id": 2854, "n": "铜质符文护腕", "q": 2, "il": 19, "es": 10000, "kw": 100, "fl": 26, "ml": 28, "fs": 1795900000, "ls": 1795950000}},
            }
        },
    }

    # Device B interned accountHeritageCats in a DIFFERENT order & progressed explore/heritage/party/gear!
    pc_b = {
        "schemaVersion": 8,
        "addonVersion": "1.7.0",
        "accountHeritageCats": ["卡利姆多", "工程学", "东部王国"],
        "accountHeritage": {
            802: {"n": "探索西部荒野", "c": 3, "max": 4, "ze": True, "cr": "哨兵岭|月溪镇|萨丁农场|西部荒野灯塔"},
            62023: {"n": "专家级工程学", "c": 2, "max": 300, "cur": 300, "done": True, "ed": "2026-12-03"},
            728: {"n": "探索杜隆塔尔", "c": 1, "max": 11, "ze": True, "cr": "剃刀岭|试炼谷"},
        },
        "characters": {
            "Player-Compact-1": {
                "meta": {"charGuid": "Player-Compact-1", "name": "铁血", "realm": "无限服", "createdAt": 1795800000},
                "summary": {
                    "currentLevel": 32,
                    "totalPlayedSec": 120000,
                    "levelPlayedSec": 4000,
                    "lastMoney": 115000,
                    "rolledUpSessions": {"count": 14, "activeSeconds": 55000, "afkSeconds": 800},
                    "rolledUpGold": {
                        "count": 460,
                        "totalIn": 135000,
                        "totalOut": 82000,
                        "maxSingleExpense": 50220,
                        "byCat": {"trainer": {"inc": 0, "exp": 82000, "net": -82000, "cnt": 3}},
                        "topExpenses": [
                            {"t": 1796131202, "a": 50220, "l": 28, "c": "trainer", "z": "暴风城"},
                            {"t": 1796250000, "a": 22000, "l": 32, "c": "trainer", "z": "暴风城"},
                        ],
                    },
                    "zoneTimeTotals": {
                        "m:1436": {"m": 1436, "z": "西部荒野", "s": 7200, "v": 6, "lo": 11, "hi": 19, "a": 1795805000, "b": 1795870000},
                    },
                },
                "exploreState": {802: "2:2,3"},  # discovered #3 on PC-B while PC-A had #1,#2!
                "zoneSessions": [{"m": 1433, "z": "赤脊山", "l": 25, "s": 3600, "a": 1795900000, "b": 1795903600, "v": 3}],
                "questEvents": [{"q": 19, "n": "萨瑞尔祖恩", "l": 25, "z": "赤脊山", "t": 1795902000, "x": 2550}],
                "deathRecords": [{"l": 25, "m": 1433, "z": "赤脊山", "t": 1795901500, "k": "黑石哨兵", "sp": "重击"}],
                "flightRecords": [{"l": 26, "s": 1795945655, "e": 1795946462, "d": 807, "fm": 1433, "fz": "赤脊山", "tm": 1453, "tz": "暴风城", "c": 150}],
                "milestones": [{"l": 26, "t": 1795927277, "ty": "level_up", "n": "晋升 Lv.26", "m": 1433, "z": "赤脊山"}],
                "partyTime": {"老牧师": {"s": 7200, "l": 1796200000, "f": 1795900000, "c": "牧师", "ct": "PRIEST", "lv": 32, "z": "荆棘谷"}},
                "gearCatalog": {2854: {"id": 2854, "n": "铜质符文护腕", "q": 2, "il": 19, "es": 18026, "kw": 234, "fl": 26, "ml": 32, "fs": 1795900000, "ls": 1796200000}},
            }
        },
    }

    merged = merge_saved_variables_dicts([pc_a, pc_b])
    cats = merged["accountHeritageCats"]
    ah = merged["accountHeritage"]
    # Category indices MUST point to the exact right names after remapping!
    assert cats[ah[802]["c"] - 1] == "东部王国"
    assert cats[ah[62023]["c"] - 1] == "工程学"
    assert cats[ah[728]["c"] - 1] == "卡利姆多"
    assert ah[62023]["done"] is True and ah[62023]["cur"] == 300

    ch = merged["characters"]["Player-Compact-1"]
    # exploreState unioned indices 1,2 + 2,3 -> "3:1,2,3"!
    assert ch["exploreState"][802] == "3:1,2,3"
    # Compact collections deduped cleanly & stayed compact
    assert len(ch["zoneSessions"]) == 1 and ch["zoneSessions"][0]["s"] == 3600 and ch["zoneSessions"][0]["v"] == 3
    assert len(ch["questEvents"]) == 1 and len(ch["deathRecords"]) == 1 and len(ch["flightRecords"]) == 1 and len(ch["milestones"]) == 1
    assert ch["partyTime"]["老牧师"]["s"] == 7200 and ch["partyTime"]["老牧师"]["lv"] == 32
    assert ch["gearCatalog"][2854]["es"] == 18026 and ch["gearCatalog"][2854]["kw"] == 234
    assert ch["summary"]["rolledUpGold"]["byCat"]["trainer"]["exp"] == 82000
    assert len(ch["summary"]["rolledUpGold"]["topExpenses"]) == 2
    assert ch["summary"]["zoneTimeTotals"]["m:1436"]["s"] == 7200 and ch["summary"]["zoneTimeTotals"]["m:1436"]["lo"] == 11
    assert ch["summary"]["rolledUpSessions"]["activeSeconds"] == 55000

    # Strict Lua round-trip idempotency
    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    out_lua = tmp_path / "compact_v8_merged.lua"
    out_lua.write_text(lua_text, encoding="utf-8")
    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    assert merge_saved_variables_dicts([reparsed, pc_a, pc_b]) == merged
    if shutil.which("luajit"):
        proc = subprocess.run(["luajit", "-bl", str(out_lua)], capture_output=True, text=True)
        assert proc.returncode == 0, proc.stderr


def test_v17_pvp_hunter_pets_and_root_telemetry_crdt_merge(tmp_path: Path) -> None:
    """Verify lossless CRDT merge for v1.6/v1.7 pvpData, hunterPets, flightDurations, discoveries & instanceEntries."""
    pc_a = {
        "schemaVersion": 8,
        "addonVersion": "1.6.2",
        "flightDurations": {"暴风城|湖畔镇": 112, "暴风城|铁炉堡": 210},
        "hunterPetDiscoveries": {
            99001: {
                "npcId": 99001,
                "name": "河林霜狼",
                "family": "wolf",
                "level": 35,
                "zone": "河林",
                "discoveredAt": 1796000000,
                "lastSeenAt": 1796000100,
            }
        },
        "instanceEntries": [
            {"t": 1796200000, "name": "血色修道院", "char": "风行者"},
        ],
        "characters": {
            "Player-V17-1": {
                "meta": {"charGuid": "Player-V17-1", "name": "风行者", "realm": "无限服", "createdAt": 1795000000},
                "summary": {"currentLevel": 45, "totalPlayedSec": 90000, "lastMoney": 500000},
                "pvpData": {
                    "kills": [
                        {
                            "id": 1,
                            "ts": 1796100000,
                            "level": 44,
                            "isBg": False,
                            "zone": "荆棘谷",
                            "victimName": "暗影刺客",
                            "classToken": "ROGUE",
                            "className": "潜行者",
                            "victimLevel": 45,
                            "honor": 188,
                            "source": "chat",
                        },
                    ],
                    "matches": [
                        {"id": 1, "ts": 1796110000, "bgKey": "wsg", "name": "战歌峡谷", "won": True, "elapsedSec": 900, "kb": 8, "hk": 22, "deaths": 2, "honor": 1650},
                    ],
                    "duels": [
                        {"id": 1, "ts": 1796120000, "opponent": "铁锤战士", "classToken": "WARRIOR", "className": "战士", "level": 45, "won": True, "zone": "铁炉堡"},
                    ],
                    "duelStreak": 2,
                    "duelBestStreak": 4,
                    "lastLifetimeHK": 120,
                },
                "hunterPets": {
                    "roster": {
                        "断牙|cat": {
                            "key": "断牙|cat",
                            "petUid": "pet-uid-01",
                            "name": "断牙",
                            "family": "豹",
                            "familyKey": "cat",
                            "npcId": 2850,
                            "level": 44,
                            "minLevel": 37,
                            "maxLevel": 44,
                            "activeSec": 14400,
                            "killsTogether": 310,
                            "bossKillsTogether": 5,
                            "deaths": 2,
                            "status": "active",
                            "firstSeenAt": 1795500000,
                            "lastSeenAt": 1796100000,
                            "note": "荒芜之地蹲守6小时",
                        }
                    },
                    "learnedSkills": {"bite": 6, "dash": 2},
                    "tamedNotable": {2850: {"at": 1795500000, "zone": "荒芜之地", "level": 37, "petName": "断牙"}},
                    "wishlist": {8211: True},
                },
                "dungeonStats": {
                    "sm": {"entries": 5, "clears": 4, "totalSec": 7200, "lastAt": 1796100000, "name": "血色修道院"},
                    "zf": {"entries": 2, "clears": 2, "totalSec": 3600, "lastAt": 1796150000, "name": "祖尔法拉克"},
                },
            }
        },
    }

    pc_b = {
        "schemaVersion": 8,
        "addonVersion": "1.7.0",
        "flightDurations": {"暴风城|湖畔镇": 115, "铁炉堡|湿地": 134},
        "hunterPetDiscoveries": {
            99001: {
                "npcId": 99001,
                "name": "河林霜狼",
                "family": "wolf",
                "level": 35,
                "zone": "河林",
                "discoveredAt": 1796050000,
                "lastSeenAt": 1796200000,
            },
            99002: {
                "npcId": 99002,
                "name": "海加尔银熊",
                "family": "bear",
                "level": 58,
                "zone": "海加尔山",
                "discoveredAt": 1796210000,
                "lastSeenAt": 1796210000,
            },
        },
        "instanceEntries": [
            {"t": 1796200000, "name": "血色修道院", "char": "风行者"},
            {"t": 1796203600, "name": "奥达曼", "char": "风行者"},
        ],
        "characters": {
            "Player-V17-1": {
                "meta": {"charGuid": "Player-V17-1", "name": "风行者", "realm": "无限服", "createdAt": 1795000000},
                "summary": {"currentLevel": 46, "totalPlayedSec": 98000, "lastMoney": 520000},
                "pvpData": {
                    "kills": [
                        {"id": 1, "ts": 1796100000, "level": 44, "isBg": False, "zone": "荆棘谷", "victimName": "暗影刺客", "honor": 0, "source": "api_delta"},
                        {"id": 2, "ts": 1796205000, "level": 46, "isBg": False, "zone": "塔纳利斯", "victimName": "寒冰法师", "classToken": "MAGE", "className": "法师", "victimLevel": 46, "honor": 210, "source": "chat"},
                    ],
                    "matches": [
                        {"id": 2, "ts": 1796215000, "bgKey": "ab", "name": "阿拉希盆地", "won": False, "elapsedSec": 1100, "kb": 4, "hk": 19, "deaths": 5, "honor": 980},
                    ],
                    "duels": [
                        {"id": 2, "ts": 1796220000, "opponent": "圣光骑士", "classToken": "PALADIN", "className": "圣骑士", "level": 46, "won": False, "zone": "铁炉堡"},
                    ],
                    "duelStreak": 0,
                    "duelBestStreak": 3,
                    "lastLifetimeHK": 145,
                    "_dedupedV162": True,
                },
                "hunterPets": {
                    "roster": {
                        "断牙|cat": {
                            "key": "断牙|cat",
                            "petUid": "pet-uid-01",
                            "name": "断牙",
                            "family": "豹",
                            "familyKey": "cat",
                            "npcId": 2850,
                            "level": 46,
                            "minLevel": 44,
                            "maxLevel": 46,
                            "activeSec": 19200,
                            "killsTogether": 420,
                            "bossKillsTogether": 7,
                            "deaths": 3,
                            "status": "stabled",
                            "firstSeenAt": 1796000000,
                            "lastSeenAt": 1796220000,
                        }
                    },
                    "learnedSkills": {"bite": 7, "prowl": 2},
                    "tamedNotable": {2850: {"at": 1795600000, "zone": "荒芜之地", "level": 37, "petName": "断牙"}},
                    "wishlist": {8211: True, 11361: True},
                },
                "dungeonStats": {
                    "sm": {"entries": 8, "clears": 7, "totalSec": 11400, "lastAt": 1796210000, "name": "血色修道院"},
                    "mara": {"entries": 1, "clears": 1, "totalSec": 2900, "lastAt": 1796220000, "name": "玛拉顿"},
                },
            }
        },
    }

    merged = merge_saved_variables_dicts([pc_a, pc_b])
    assert merged["flightDurations"]["暴风城|湖畔镇"] == 115
    assert merged["flightDurations"]["暴风城|铁炉堡"] == 210
    assert merged["flightDurations"]["铁炉堡|湿地"] == 134
    assert len(merged["hunterPetDiscoveries"]) == 2
    assert merged["hunterPetDiscoveries"][99001]["discoveredAt"] == 1796000000
    assert merged["hunterPetDiscoveries"][99001]["lastSeenAt"] == 1796200000
    assert len(merged["instanceEntries"]) == 2

    ch = merged["characters"]["Player-V17-1"]
    pvp = ch["pvpData"]
    assert len(pvp["kills"]) == 2
    assert pvp["kills"][0]["classToken"] == "ROGUE" and pvp["kills"][0]["honor"] == 188
    assert len(pvp["matches"]) == 2
    assert len(pvp["duels"]) == 2
    assert pvp["duelBestStreak"] == 4
    assert pvp["duelStreak"] == 0
    assert pvp["lastLifetimeHK"] == 145
    assert pvp["_dedupedV162"] is True

    hp = ch["hunterPets"]
    bt = hp["roster"]["断牙|cat"]
    assert bt["minLevel"] == 37 and bt["maxLevel"] == 46
    assert bt["activeSec"] == 19200 and bt["killsTogether"] == 420
    assert bt["firstSeenAt"] == 1795500000 and bt["note"] == "荒芜之地蹲守6小时"
    assert hp["learnedSkills"]["bite"] == 7 and hp["learnedSkills"]["dash"] == 2 and hp["learnedSkills"]["prowl"] == 2
    assert hp["tamedNotable"][2850]["at"] == 1795500000

    ds = ch["dungeonStats"]
    assert ds["sm"]["entries"] == 8 and ds["sm"]["clears"] == 7 and ds["sm"]["totalSec"] == 11400
    assert ds["zf"]["entries"] == 2 and ds["mara"]["entries"] == 1

    lua_text = dump_saved_variables(merged, "ForeverTaleDB")
    reparsed = parse_saved_variables(lua_text)["ForeverTaleDB"]
    assert merge_saved_variables_dicts([reparsed, pc_a, pc_b]) == merged
