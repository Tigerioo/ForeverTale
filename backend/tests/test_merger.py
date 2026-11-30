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
