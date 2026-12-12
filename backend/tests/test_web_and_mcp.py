"""Tests for FastAPI Web Companion endpoints and MCP Server tools."""

from __future__ import annotations

import json
from pathlib import Path

from fastapi.testclient import TestClient

from azeroth_chronicle import mcp_server
from azeroth_chronicle.sync import seed_demo_data
from azeroth_chronicle.web_app import create_app


def test_web_app_endpoints(tmp_path: Path) -> None:
    db_file = tmp_path / "web.db"
    app = create_app(db_file)
    client = TestClient(app)

    # Empty state health check & index HTML
    assert client.get("/api/health").json()["characters"] == 0
    assert client.get("/").status_code == 200

    # Seed demo via API
    r_seed = client.post("/api/seed-demo")
    assert r_seed.status_code == 200
    assert r_seed.json()["seeded"] is True

    # Core analytics endpoints
    chars = client.get("/api/characters").json()
    assert len(chars) == 1
    assert chars[0]["name"] == "艾尔文之光"

    ov = client.get("/api/overview").json()
    assert ov["kpis"]["quest_count"] > 500
    assert len(ov["level_curve"]) == 59

    journey = client.get("/api/journey?from_level=30&to_level=40").json()
    assert journey["summary"]["levels_recorded"] == 11
    assert any(z["zone_name"] == "荆棘谷" for z in journey["top_zones"])

    zones = client.get("/api/zones").json()
    assert len(zones["zones"]) >= 8

    nem = client.get("/api/nemesis").json()
    assert nem["nemesis"][0]["killer_name"] == "迪菲亚掠夺者"
    assert nem["nemesis"][0]["avenged"] is True

    gold = client.get("/api/gold").json()
    assert any(e["category"] == "mount" for e in gold["biggest_expenses"])

    flights = client.get("/api/flights").json()
    assert flights["summary"]["total_flights"] == 3
    assert flights["top_routes"][0]["route"] == "暴风城 → 赤脊山"

    legacy = client.get("/api/legacy").json()
    assert legacy["summary"]["completed_challenges"] >= 2
    assert legacy["near_complete"][0]["name"] == "探索暮色森林"
    assert "乌鸦岭墓地" in legacy["near_complete"][0]["missing"]

    report = client.get("/api/travel-report").json()
    assert report["filename"].startswith("ForeverTale-")
    assert "ForeverTale · 艾泽拉斯旅行手账" in report["markdown"]
    assert "最深足迹 TOP 6" in report["markdown"]

    xl_resp = client.get("/api/export-excel")
    assert xl_resp.status_code == 200
    assert "spreadsheetml" in xl_resp.headers["content-type"]
    import io
    from openpyxl import load_workbook

    wb = load_workbook(io.BytesIO(xl_resp.content))
    assert set([
        "旅途总览", "野外足迹", "升级编年史", "财富明细", "宿敌与战友",
        "鸟点航旅", "随笔与高光", "任务明细", "传承档案", "兵器谱图鉴", "装备寿命与换装", "声望与生涯档案",
    ]).issubset(set(wb.sheetnames))
    assert wb["旅途总览"].max_row >= 10
    assert wb["野外足迹"].max_row >= 5


def test_sync_forevertale_saved_variables(tmp_path: Path) -> None:
    from azeroth_chronicle.sync import sync_lua_file

    lua_file = tmp_path / "ForeverTale.lua"
    lua_file.write_text(
        """
ForeverTaleDB = {
    ["schemaVersion"] = 4,
    ["characters"] = {
        ["Player-FT-1"] = {
            ["meta"] = { ["name"] = "风行旅人", ["realm"] = "无限服", ["className"] = "猎人" },
            ["summary"] = { ["currentLevel"] = 18, ["totalPlayedSec"] = 7200, ["totalQuests"] = 25 },
            ["milestones"] = {
                { ["id"] = 1, ["type"] = "custom_note", ["title"] = "暮色森林夜色真美", ["level"] = 18, ["zone"] = "暮色森林", ["recordedAt"] = 1795000000 }
            }
        }
    }
}
""",
        encoding="utf-8",
    )
    db_file = tmp_path / "ft.db"
    res = sync_lua_file(lua_file, db_file)
    assert "Player-FT-1" in res

    client = TestClient(create_app(db_file))
    report = client.get("/api/travel-report").json()
    assert "暮色森林夜色真美" in report["markdown"]


def test_mcp_server_tools(tmp_path: Path, monkeypatch) -> None:
    db_file = tmp_path / "mcp.db"
    seed_demo_data(db_file)
    monkeypatch.setattr(mcp_server, "DB_PATH", db_file)

    chars = json.loads(mcp_server.list_characters())
    assert len(chars) == 1

    journey = json.loads(mcp_server.get_level_journey(from_level=30, to_level=40))
    assert journey["summary"]["levels_recorded"] == 11

    nem = json.loads(mcp_server.get_nemesis_and_kills(top_n=5))
    assert nem["nemesis"][0]["killer_name"] == "迪菲亚掠夺者"

    fl = json.loads(mcp_server.get_flight_analytics(top_n=5))
    assert fl["summary"]["total_flights"] == 3

    leg = json.loads(mcp_server.get_legacy_progress(only_near_complete=True))
    assert leg["near_complete"][0]["name"] == "探索暮色森林"

    sql_res = json.loads(mcp_server.query_chronicle_sql("SELECT COUNT(*) AS cnt FROM level_history"))
    assert sql_res["rows"][0]["cnt"] == 59

    bad_sql = json.loads(mcp_server.query_chronicle_sql("DROP TABLE level_history"))
    assert "error" in bad_sql


def test_mcp_empty_db_error_mentions_forevertale_lua(tmp_path: Path, monkeypatch) -> None:
    db_file = tmp_path / "empty_mcp.db"
    monkeypatch.setattr(mcp_server, "DB_PATH", db_file)

    err = json.loads(mcp_server.get_character_overview())
    assert "error" in err
    assert "ForeverTale.lua" in err["error"]


def test_v17_pvp_pets_stamps_api_excel_and_mcp(tmp_path: Path, monkeypatch) -> None:
    from openpyxl import load_workbook
    import io
    from azeroth_chronicle.sync import sync_lua_file

    lua_file = tmp_path / "ForeverTale.lua"
    lua_file.write_text(
        """
ForeverTaleDB = {
    ["schemaVersion"] = 8,
    ["addonVersion"] = "1.7.0",
    ["characters"] = {
        ["Player-V17-UI"] = {
            ["meta"] = { ["name"] = "孤狼游侠", ["realm"] = "无限服", ["className"] = "猎人", ["classToken"] = "HUNTER" },
            ["summary"] = { ["currentLevel"] = 60, ["totalPlayedSec"] = 180000, ["totalQuests"] = 420 },
            ["serverProfile"] = {
                ["updatedAt"] = 1796250000,
                ["pvp"] = { ["lifetimeHK"] = 850, ["rankNumber"] = 7, ["rankName"] = "骑士队长" },
            },
            ["pvpData"] = {
                ["kills"] = {
                    { ["id"] = 1, ["ts"] = 1796200000, ["level"] = 60, ["isBg"] = false, ["zone"] = "东瘟疫之地", ["victimName"] = "血刃", ["classToken"] = "ROGUE", ["className"] = "潜行者", ["victimLevel"] = 60, ["honor"] = 240, ["source"] = "chat" },
                    { ["id"] = 2, ["ts"] = 1796201000, ["level"] = 60, ["isBg"] = false, ["zone"] = "东瘟疫之地", ["victimName"] = "霜火", ["classToken"] = "MAGE", ["className"] = "法师", ["victimLevel"] = 60, ["honor"] = 198, ["source"] = "chat" },
                    { ["id"] = 3, ["ts"] = 1796202000, ["level"] = 60, ["isBg"] = true, ["bgKey"] = "ab", ["zone"] = "阿拉希盆地", ["victimName"] = "牛头战", ["classToken"] = "WARRIOR", ["className"] = "战士", ["honor"] = 65, ["source"] = "chat" },
                },
                ["matches"] = {
                    { ["id"] = 1, ["ts"] = 1796203000, ["bgKey"] = "ab", ["name"] = "阿拉希盆地", ["won"] = true, ["elapsedSec"] = 1020, ["kb"] = 11, ["hk"] = 34, ["deaths"] = 3, ["honor"] = 2150 },
                },
                ["duels"] = {
                    { ["id"] = 1, ["ts"] = 1796204000, ["opponent"] = "暗影牧", ["classToken"] = "PRIEST", ["className"] = "牧师", ["level"] = 60, ["won"] = true, ["zone"] = "铁炉堡" },
                },
            },
            ["hunterPets"] = {
                ["roster"] = {
                    ["断牙|cat"] = {
                        ["name"] = "断牙", ["family"] = "豹", ["familyKey"] = "cat", ["npcId"] = 2850,
                        ["level"] = 60, ["minLevel"] = 37, ["maxLevel"] = 60,
                        ["activeSec"] = 36000, ["killsTogether"] = 980, ["bossKillsTogether"] = 18,
                        ["status"] = "active", ["tamedZone"] = "荒芜之地", ["note"] = "1.0攻速神宠",
                        ["firstSeenAt"] = 1795000000, ["lastSeenAt"] = 1796250000,
                    },
                },
            },
            ["stampTiers"] = { ["explorer"] = 5, ["pvp_hunter"] = 3 },
            ["equippedStamps"] = { "explorer" },
        }
    }
}
""",
        encoding="utf-8",
    )
    db_file = tmp_path / "v17.db"
    res = sync_lua_file(lua_file, db_file)
    assert res["Player-V17-UI"]["pvp_kills"] == 3
    assert res["Player-V17-UI"]["pvp_matches"] == 1
    assert res["Player-V17-UI"]["pvp_duels"] == 1
    assert res["Player-V17-UI"]["hunter_pets"] == 1
    assert res["Player-V17-UI"]["stamps"] == 2

    client = TestClient(create_app(db_file))
    pvp = client.get("/api/pvp").json()
    assert pvp["summary"]["lifetime_hk"] == 850
    assert pvp["summary"]["world_kills"] == 2
    assert pvp["summary"]["bg_win_rate"] == 100.0
    assert pvp["summary"]["duel_win_rate"] == 100.0
    assert len(pvp["world_class_breakdown"]) == 2

    sp = client.get("/api/stamps-pets").json()
    assert sp["pets"]["total"] == 1
    assert sp["pets"]["roster"][0]["name"] == "断牙"
    assert sp["stamps"]["total_stars"] == 8
    assert sp["stamps"]["equipped"] == ["explorer"]

    # Excel export includes new PvP & Hunter Pets sheets
    xlsx_resp = client.get("/api/export-excel")
    assert xlsx_resp.status_code == 200
    wb = load_workbook(io.BytesIO(xlsx_resp.content))
    assert "PvP战绩" in wb.sheetnames
    assert "猎人宠物" in wb.sheetnames

    # MCP tools expose PvP & Pets/Stamps cleanly
    monkeypatch.setattr(mcp_server, "DB_PATH", db_file)
    mcp_pvp = json.loads(mcp_server.get_pvp_analytics())
    assert mcp_pvp["summary"]["world_kills"] == 2
    mcp_pets = json.loads(mcp_server.get_pets_and_stamps())
    assert mcp_pets["pets"]["total"] == 1
