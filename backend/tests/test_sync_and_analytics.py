"""Integration tests for SavedVariables sync, idempotency, screenshots, and analytics."""

from __future__ import annotations

from pathlib import Path

import pytest

from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.sync import seed_demo_data, sync_lua_file

SAMPLE_LUA = """
AzerothChronicleDB = {
    ["schemaVersion"] = 1,
    ["characters"] = {
        ["Player-Forever-999"] = {
            ["meta"] = {
                ["charGuid"] = "Player-Forever-999",
                ["name"] = "暴风守望",
                ["realm"] = "无限一区",
                ["faction"] = "Alliance",
                ["race"] = "人类",
                ["classToken"] = "PALADIN",
                ["className"] = "圣骑士",
                ["flavor"] = "forever",
                ["createdAt"] = 1795000000,
            },
            ["summary"] = {
                ["currentLevel"] = 16,
                ["totalPlayedSec"] = 18000,
                ["levelPlayedSec"] = 2400,
                ["lastMoney"] = 45600,
            },
            ["sessions"] = {
                {
                    ["sessionId"] = "sess-1",
                    ["loginAt"] = 1795000000,
                    ["logoutAt"] = 1795010000,
                    ["activeSeconds"] = 9000,
                    ["afkSeconds"] = 1000,
                    ["xpGained"] = 12000,
                    ["copperDelta"] = 25000,
                    ["startLevel"] = 14,
                    ["endLevel"] = 16,
                },
            },
            ["levelHistory"] = {
                {
                    ["id"] = 1,
                    ["level"] = 15,
                    ["reachedAt"] = 1795005000,
                    ["levelPlayedSec"] = 4200,
                    ["totalPlayedSec"] = 14000,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["triggerSource"] = "完成任务：西部荒野人民军",
                },
                {
                    ["id"] = 2,
                    ["level"] = 16,
                    ["reachedAt"] = 1795009500,
                    ["levelPlayedSec"] = 4000,
                    ["totalPlayedSec"] = 18000,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["triggerSource"] = "击杀 迪菲亚掠夺者",
                },
            },
            ["zoneSessions"] = {
                {
                    ["id"] = 3,
                    ["sessionId"] = "sess-1",
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["enteredAt"] = 1795000000,
                    ["leftAt"] = 1795009000,
                    ["activeSeconds"] = 7200,
                },
            },
            ["questEvents"] = {
                {
                    ["id"] = 4,
                    ["questId"] = 12,
                    ["title"] = "西部荒野人民军",
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["acceptedAt"] = 1795001000,
                    ["turnedInAt"] = 1795004900,
                    ["xpReward"] = 950,
                    ["copperReward"] = 5000,
                },
            },
            ["combatStats"] = {
                ["2026-11-18|15|1436|121|迪菲亚掠夺者|normal"] = 18,
            },
            ["deathRecords"] = {
                {
                    ["id"] = 5,
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["diedAt"] = 1795002000,
                    ["killerName"] = "迪菲亚掠夺者",
                    ["killingSpell"] = "火球术",
                    ["damageAmount"] = 160,
                },
                {
                    ["id"] = 6,
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["diedAt"] = 1795003000,
                    ["killerName"] = "迪菲亚掠夺者",
                    ["killingSpell"] = "火球术",
                    ["damageAmount"] = 172,
                },
            },
            ["goldLedger"] = {
                {
                    ["id"] = 7,
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["recordedAt"] = 1795004900,
                    ["deltaCopper"] = 5000,
                    ["balanceCopper"] = 46600,
                    ["category"] = "quest",
                },
                {
                    ["id"] = 8,
                    ["level"] = 15,
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                    ["recordedAt"] = 1795005100,
                    ["deltaCopper"] = -1000,
                    ["balanceCopper"] = 45600,
                    ["category"] = "repair",
                },
            },
            ["milestones"] = {
                {
                    ["id"] = 9,
                    ["level"] = 16,
                    ["occurredAt"] = 1795009600,
                    ["type"] = "custom_note",
                    ["title"] = "终于清理完月溪镇的迪菲亚！",
                    ["mapId"] = 1436,
                    ["zone"] = "西部荒野",
                },
            },
            ["partyTime"] = {
                ["圣光牧师-无限一区"] = {
                    ["seconds"] = 3600,
                    ["lastSeen"] = 1795009000,
                    ["className"] = "牧师",
                },
            },
            ["flightRecords"] = {
                {
                    ["id"] = 10,
                    ["level"] = 15,
                    ["startedAt"] = 1795001000,
                    ["landedAt"] = 1795001125,
                    ["durationSec"] = 125,
                    ["fromMapId"] = 1453,
                    ["fromZone"] = "暴风城",
                    ["toMapId"] = 1436,
                    ["toZone"] = "西部荒野",
                    ["costCopper"] = 100,
                },
            },
        },
    },
}
"""


def test_sync_idempotency_and_analytics(tmp_path: Path) -> None:
    lua_file = tmp_path / "AzerothChronicle.lua"
    db_file = tmp_path / "chronicle.db"
    lua_file.write_text(SAMPLE_LUA, encoding="utf-8")

    # Sync twice to verify strict idempotency
    sync_lua_file(lua_file, db_file)
    sync_lua_file(lua_file, db_file)

    an = ChronicleAnalytics(db_file)
    chars = an.list_characters()
    assert len(chars) == 1
    assert chars[0]["name"] == "暴风守望"

    guid = an.resolve_char_guid("暴风守望")
    assert guid == "Player-Forever-999"

    ov = an.get_character_overview(guid)
    assert ov["kpis"]["quest_count"] == 1
    assert ov["kpis"]["total_kills"] == 18
    assert ov["kpis"]["total_deaths"] == 2
    assert ov["top_nemesis"]["killer_name"] == "迪菲亚掠夺者"
    assert ov["top_nemesis"]["deaths_caused"] == 2
    assert ov["top_nemesis"]["revenge_kills"] == 18
    assert ov["top_companion"]["name"] == "圣光牧师-无限一区"
    assert "恩怨必报" in ov["adventurer_profile"]["title"]

    journey = an.get_level_journey(guid, 15, 16)
    assert journey["summary"]["levels_recorded"] == 2
    assert journey["summary"]["quests_completed"] == 1

    gold = an.get_gold_analytics(guid)
    cats = {r["category"]: r for r in gold["by_category"]}
    assert cats["quest"]["income_gold"] == 0.5
    assert cats["repair"]["expense_gold"] == 0.1

    flights = an.get_flight_analytics(guid)
    assert flights["summary"]["total_flights"] == 1
    assert flights["top_routes"][0]["route"] == "暴风城 → 西部荒野"


def test_readonly_sql_safety(tmp_path: Path) -> None:
    db_file = tmp_path / "demo.db"
    seed_demo_data(db_file)
    an = ChronicleAnalytics(db_file)

    ok = an.query_readonly_sql("SELECT name, current_level FROM characters")
    assert ok["row_count"] == 1
    assert ok["rows"][0]["current_level"] == 60

    with pytest.raises(ValueError):
        an.query_readonly_sql("DELETE FROM characters")

    with pytest.raises(ValueError):
        an.query_readonly_sql("SELECT 1; DROP TABLE characters")


SAMPLE_SCHEMA_V8_LUA = """
ForeverTaleDB = {
    ["schemaVersion"] = 8,
    ["addonVersion"] = "1.7.0",
    ["accountHeritage"] = {
        [9001] = {
            ["id"] = 9001,
            ["name"] = "圣骑士之路：达到 60 级",
            ["catName"] = "职业传承",
            ["isLegacyPoint"] = true,
            ["completed"] = true,
            ["cur"] = 60,
            ["max"] = 60,
            ["earnedDate"] = "2026-12-01",
        },
        [9002] = {
            ["id"] = 9002,
            ["name"] = "艾泽拉斯探索大师",
            ["catName"] = "探索",
            ["isLegacyPoint"] = true,
            ["completed"] = false,
            ["cur"] = 30,
            ["max"] = 43,
        },
    },
    ["characters"] = {
        ["Player-Forever-V8"] = {
            ["meta"] = {
                ["charGuid"] = "Player-Forever-V8",
                ["name"] = "星辉旅者",
                ["realm"] = "无限一区",
                ["faction"] = "Alliance",
                ["classToken"] = "MAGE",
                ["className"] = "法师",
                ["createdAt"] = 1795000000,
            },
            ["summary"] = {
                ["currentLevel"] = 48,
                ["totalPlayedSec"] = 240000,
                ["levelPlayedSec"] = 5000,
                ["lastMoney"] = 380000,
                ["zoneTimeTotals"] = {
                    ["艾尔文森林"] = 10800,
                    ["西部荒野"] = 7200,
                },
            },
            ["exploreState"] = {
                [778] = {
                    ["id"] = 778,
                    ["name"] = "探索暮色森林",
                    ["zoneKey"] = "暮色森林",
                    ["cur"] = 9,
                    ["max"] = 11,
                    ["completed"] = false,
                    ["missing"] = { "乌鸦岭墓地", "黎明森林" },
                },
            },
            ["zoneSessions"] = {
                {
                    ["t"] = 1796200000,
                    ["lt"] = 1796203600,
                    ["s"] = 3600,
                    ["m"] = 1436,
                    ["z"] = "西部荒野",
                    ["l"] = 18,
                },
            },
            ["rolledUpGold"] = {
                ["count"] = 450,
                ["cutoffTs"] = 1796100000,
                ["byCategory"] = {
                    ["quest"] = { ["income"] = 100000, ["expense"] = 0, ["count"] = 200 },
                    ["repair"] = { ["income"] = 0, ["expense"] = 50000, ["count"] = 80 },
                },
            },
            ["goldLedger"] = {
                { ["t"] = 1796201000, ["d"] = 20000, ["c"] = "quest", ["z"] = "塔纳利斯", ["l"] = 48 },
                { ["t"] = 1796202000, ["d"] = -5000, ["c"] = "repair", ["z"] = "塔纳利斯", ["l"] = 48 },
                { ["ts"] = 1796203000, ["delta"] = -15000, ["category"] = "ah", ["zone"] = "暴风城", ["level"] = 48 },
            },
        },
    },
}
"""


def test_sync_schema_v8_short_gold_rollups_and_account_heritage(tmp_path: Path) -> None:
    lua_file = tmp_path / "ForeverTale.lua"
    db_file = tmp_path / "v8.db"
    lua_file.write_text(SAMPLE_SCHEMA_V8_LUA, encoding="utf-8")

    # Sync twice to verify strict idempotency on short keys + rollups + accountHeritage
    sync_lua_file(lua_file, db_file)
    sync_lua_file(lua_file, db_file)

    an = ChronicleAnalytics(db_file)
    guid = an.resolve_char_guid("星辉旅者")
    assert guid == "Player-Forever-V8"

    # Gold analytics: rolledUpGold + short-key + verbose-key rows summed accurately
    gold = an.get_gold_analytics(guid)
    cats = {r["category"]: r for r in gold["by_category"]}
    assert cats["quest"]["income_gold"] == 12.0   # 10g rolled up + 2g short-key
    assert cats["repair"]["expense_gold"] == 5.5  # 5g rolled up + 0.5g short-key
    assert cats["ah"]["expense_gold"] == 1.5      # 1.5g verbose-key
    # Biggest single expense must come from granular rows (ah 1.5g), NOT aggregate repair rollup (5g)
    assert gold["biggest_expenses"][0]["category"] == "ah"
    assert gold["biggest_expenses"][0]["spent_gold"] == 1.5
    # Level progression must not contain synthetic Lv.0 rollup bucket
    assert all(row["level"] > 0 for row in gold["net_worth_by_level"])

    # Zone footprint: combines summary.zoneTimeTotals + granular compact zoneSessions
    zf = an.get_zone_footprint(guid)
    zones_by_name = {z["zone_name"]: z for z in zf["zones"]}
    assert zones_by_name["艾尔文森林"]["seconds"] == 10800
    assert zones_by_name["西部荒野"]["seconds"] == 10800  # 7200 rolled up + 3600 recent

    # Legacy progress: combines top-level accountHeritage + per-char exploreState
    leg = an.get_legacy_progress(char_guid=guid)
    assert leg["summary"]["total_challenges"] == 3
    assert leg["summary"]["completed_challenges"] >= 1
    assert leg["summary"]["explore_total"] == 1
    near_names = {c["name"] for c in leg["near_complete"]}
    assert "探索暮色森林" in near_names
    assert "艾泽拉斯探索大师" in near_names
