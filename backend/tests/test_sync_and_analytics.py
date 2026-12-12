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


SAMPLE_COMPACT_REAL_V8_LUA = """
ForeverTaleDB = {
    ["schemaVersion"] = 8,
    ["addonVersion"] = "1.7.0",
    ["accountHeritageCats"] = { "东部王国", "战士", "工程学" },
    ["accountHeritage"] = {
        [802] = {
            ["n"] = "探索西部荒野",
            ["c"] = 1,
            ["max"] = 4,
            ["ze"] = true,
            ["cr"] = "哨兵岭|月溪镇|萨丁农场|西部荒野灯塔",
            ["d"] = "探索西部荒野。",
            ["i"] = 236852,
        },
        [780] = {
            ["n"] = "探索赤脊山",
            ["c"] = 1,
            ["max"] = 2,
            ["ze"] = true,
            ["cr"] = "湖畔镇|石堡要塞",
        },
        [62023] = {
            ["n"] = "专家级工程学",
            ["c"] = 3,
            ["max"] = 300,
            ["cur"] = 300,
            ["done"] = true,
            ["p"] = 10,
            ["ed"] = "2026-12-02",
        },
    },
    ["characters"] = {
        ["Player-6960-COMPACT"] = {
            ["meta"] = {
                ["charGuid"] = "Player-6960-COMPACT",
                ["name"] = "铁血行者",
                ["realm"] = "无限一区",
                ["faction"] = "Alliance",
                ["classToken"] = "WARRIOR",
                ["className"] = "战士",
                ["createdAt"] = 1795800000,
            },
            ["summary"] = {
                ["currentLevel"] = 34,
                ["totalPlayedSec"] = 150000,
                ["levelPlayedSec"] = 3600,
                ["lastMoney"] = 210000,
                ["rolledUpSessions"] = { ["count"] = 20, ["activeSeconds"] = 90000, ["afkSeconds"] = 1200 },
                ["rolledUpGold"] = {
                    ["count"] = 500,
                    ["totalIn"] = 150000,
                    ["totalOut"] = 85000,
                    ["maxSingleExpense"] = 50220,
                    ["byCat"] = {
                        ["quest"] = { ["inc"] = 100000, ["exp"] = 0, ["net"] = 100000, ["cnt"] = 30 },
                        ["trainer"] = { ["inc"] = 0, ["exp"] = 85000, ["net"] = -85000, ["cnt"] = 2 },
                        ["other"] = { ["inc"] = 50000, ["exp"] = 0, ["net"] = 50000, ["cnt"] = 468 },
                    },
                    ["byLevel"] = { [28] = 90696, [31] = 133061 },
                    ["dayNet"] = { ["2026-12-01"] = 40000 },
                    ["topExpenses"] = {
                        { ["t"] = 1796131202, ["a"] = 50220, ["l"] = 28, ["c"] = "trainer", ["z"] = "暴风城" },
                        { ["t"] = 1796200000, ["a"] = 34780, ["l"] = 31, ["c"] = "trainer", ["z"] = "暴风城" },
                    },
                },
                ["zoneTimeTotals"] = {
                    ["m:1436"] = { ["m"] = 1436, ["z"] = "西部荒野", ["s"] = 5400, ["v"] = 4, ["lo"] = 12, ["hi"] = 18, ["a"] = 1795810000, ["b"] = 1795850000 },
                },
            },
            ["exploreState"] = {
                [802] = "3:1,2,3",
                [780] = true,
            },
            ["zoneSessions"] = {
                { ["m"] = 1436, ["z"] = "西部荒野", ["l"] = 18, ["s"] = 1800, ["a"] = 1795860000, ["b"] = 1795861800, ["v"] = 2 },
                { ["m"] = 1433, ["z"] = "赤脊山", ["l"] = 25, ["s"] = 3600, ["a"] = 1795900000, ["b"] = 1795903600, ["v"] = 3 },
            },
            ["questEvents"] = {
                { ["q"] = 19, ["n"] = "萨瑞尔祖恩", ["l"] = 25, ["m"] = 1433, ["z"] = "赤脊山", ["t"] = 1795902000, ["a"] = 1795901000, ["x"] = 2550, ["c"] = 4500 },
            },
            ["deathRecords"] = {
                { ["l"] = 25, ["m"] = 1433, ["z"] = "赤脊山", ["sz"] = "石堡", ["t"] = 1795901500, ["k"] = "黑石哨兵", ["sp"] = "致命一击", ["dm"] = 240 },
            },
            ["goldLedger"] = {
                { ["t"] = 1796340000, ["d"] = 15000, ["b"] = 215000, ["c"] = "quest", ["l"] = 34, ["z"] = "荆棘谷" },
                { ["t"] = 1796345000, ["d"] = -5000, ["b"] = 210000, ["c"] = "repair", ["l"] = 34, ["z"] = "荆棘谷" },
            },
            ["milestones"] = {
                { ["l"] = 34, ["t"] = 1796346000, ["ty"] = "custom_note", ["n"] = "踏入荆棘谷狩猎", ["m"] = 1434, ["z"] = "荆棘谷", ["sz"] = "藏宝海湾", ["d"] = { ["note"] = true } },
            },
            ["flightRecords"] = {
                { ["l"] = 26, ["s"] = 1795945655, ["e"] = 1795946462, ["d"] = 807, ["fm"] = 1433, ["fz"] = "赤脊山", ["fs"] = "湖畔镇", ["tm"] = 1453, ["tz"] = "暴风城", ["ts"] = "贸易区", ["c"] = 150 },
            },
            ["partyTime"] = {
                ["老牧师"] = { ["s"] = 7200, ["l"] = 1796300000, ["f"] = 1795900000, ["c"] = "牧师", ["ct"] = "PRIEST", ["lv"] = 34, ["z"] = "荆棘谷", ["dr"] = 2, ["bk"] = 6 },
            },
            ["gearCatalog"] = {
                [2854] = { ["id"] = 2854, ["n"] = "铜质符文护腕", ["q"] = 2, ["il"] = 19, ["sl"] = 9, ["sn"] = "手腕", ["et"] = "锁甲", ["es"] = 18026, ["kw"] = 234, ["fl"] = 26, ["ml"] = 30, ["fs"] = 1796049580, ["ls"] = 1796226914, ["fz"] = "暴风城监狱", ["iw"] = false },
            },
        },
    },
}
"""


def test_sync_perf_core_compact_schema_v8_full_layout(tmp_path: Path) -> None:
    """Verify exact alignment with perf-core's compact Schema v8 layout (all 10 compacted tables)."""
    lua_file = tmp_path / "ForeverTale.lua"
    db_file = tmp_path / "compact_v8.db"
    lua_file.write_text(SAMPLE_COMPACT_REAL_V8_LUA, encoding="utf-8")

    # Sync twice to verify strict idempotency
    sync_lua_file(lua_file, db_file)
    sync_lua_file(lua_file, db_file)

    an = ChronicleAnalytics(db_file)
    guid = an.resolve_char_guid("铁血行者")
    assert guid == "Player-6960-COMPACT"

    ov = an.get_character_overview(guid)
    assert ov["kpis"]["quest_count"] == 1
    assert ov["kpis"]["total_deaths"] == 1
    assert ov["top_nemesis"]["killer_name"] == "黑石哨兵"
    assert ov["top_companion"]["name"] == "老牧师"
    assert ov["top_companion"]["hours"] == 2.0

    # Gold: byCat + recent goldLedger summed cleanly, NO fake meta-key categories (totalIn/totalOut/maxSingleExpense)
    gold = an.get_gold_analytics(guid)
    cats = {r["category"]: r for r in gold["by_category"]}
    assert set(cats.keys()) == {"quest", "trainer", "other", "repair"}
    assert cats["quest"]["income_gold"] == 11.5   # 10g rolledUpGold.byCat + 1.5g recent
    assert cats["trainer"]["expense_gold"] == 8.5 # 8.5g rolledUpGold.byCat (NOT double-counted with topExpenses!)
    assert cats["repair"]["expense_gold"] == 0.5
    # Historical biggest expense from rolledUpGold.topExpenses preserved!
    assert gold["biggest_expenses"][0]["category"] == "trainer"
    assert gold["biggest_expenses"][0]["spent_gold"] == 50220 / 10000  # Keep the last 20 copper.

    # Zones: summary.zoneTimeTotals ({m,z,s,v,lo,hi,a,b}) + compact zoneSessions ({a,b,s,m,z})
    zf = an.get_zone_footprint(guid)
    zones = {z["zone_name"]: z for z in zf["zones"]}
    assert zones["西部荒野"]["seconds"] == 7200  # 5400 rolled + 1800 recent
    assert zones["赤脊山"]["seconds"] == 3600

    # Flights & Milestones
    fl = an.get_flight_analytics(guid)
    assert fl["summary"]["total_flights"] == 1
    assert fl["summary"]["total_flight_minutes"] == 13.4
    assert fl["top_routes"][0]["route"] == "赤脊山 → 暴风城"
    ms = an.get_milestones(guid)
    assert len(ms) == 1 and ms[0]["title"] == "踏入荆棘谷狩猎"

    # accountHeritage + accountHeritageCats + compact exploreState ("3:1,2,3" & true)
    leg = an.get_legacy_progress(char_guid=guid)
    assert leg["summary"]["total_challenges"] == 3
    assert leg["summary"]["completed_challenges"] == 2  # 780 (true) + 62023 (done)
    assert leg["summary"]["explore_total"] == 2
    assert leg["summary"]["explore_completed"] == 1
    assert len(leg["near_complete"]) == 1
    wf = leg["near_complete"][0]
    assert wf["name"] == "探索西部荒野"
    assert wf["cat_name"] == "东部王国"
    assert wf["cur_val"] == 3 and wf["max_val"] == 4
    assert wf["missing"] == ["西部荒野灯塔"]

    # Gear catalog compact fields synced cleanly
    gc = an.query_readonly_sql("SELECT item_id, name, equipped_sec, kills_with, min_level, max_level FROM gear_catalog")
    assert gc["row_count"] == 1
    assert gc["rows"][0]["name"] == "铜质符文护腕"
    assert gc["rows"][0]["equipped_sec"] == 18026
    assert gc["rows"][0]["kills_with"] == 234
