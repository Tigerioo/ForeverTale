"""Verify native statistics, tracked totals and retained events remain distinct."""

from pathlib import Path

import pytest

from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.db import get_connection, ts_to_iso
from azeroth_chronicle.excel_export import build_character_workbook
from azeroth_chronicle.merger import dump_saved_variables
from azeroth_chronicle.sync import sync_lua_file


def import_character(tmp_path: Path, char: dict) -> ChronicleAnalytics:
    save, db = tmp_path / "ForeverTale.lua", tmp_path / "test.db"
    save.write_text(dump_saved_variables({"schemaVersion": 8, "characters": {"A": char}}), encoding="utf-8")
    sync_lua_file(save, db)
    return ChronicleAnalytics(db)


def test_source_priority_and_exports(tmp_path: Path) -> None:
    char = {
        "meta": {"name": "测试角色"},
        "summary": {"totalQuests": 9, "totalKills": 80},
        "questEvents": [{"id": 1, "title": "任务", "turnedInAt": 100}],
        "combatStats": {"2026-12-12|15|1436|121|豺狼人|normal": 8},
        "deathRecords": [{"id": 2, "diedAt": 105}],
        "serverProfile": {
            "completedQuestsTotal": 888,
            "statMap": {98: "0", 107: "--"},
            "statSync": {"updatedAt": 150, "retainedAt": {98: 120}},
        },
    }
    an = import_character(tmp_path, char)
    overview = an.get_character_overview("A")
    assert overview["kpi_sources"] == {
        "quest_count": {
            "source": "server_snapshot", "official": 0, "tracked": 9, "detail": 1, "verified_at": ts_to_iso(120),
        },
        "total_kills": {
            "source": "tracked", "official": None, "tracked": 80, "detail": 8, "verified_at": "",
        },
        "total_deaths": {
            "source": "detail", "official": None, "tracked": None, "detail": 1, "verified_at": "",
        },
    }
    kpis = overview["kpis"]
    assert (kpis["quest_count"], kpis["total_kills"], kpis["total_deaths"]) == (0, 80, 1)
    report = an.build_travel_journal_markdown("A")["markdown"]
    assert "任务取自官方快照 · 击杀取自本地累计 · 阵亡取自保留明细" in report
    _, wb = build_character_workbook(an.db_path, "A")
    rows = {r[0]: r[1:] for r in wb["旅途总览"].values}
    assert rows["任务统计来源"] == ("官方快照", "官方读取时间 (UTC)", "1970-01-01 00:02:00")
    assert rows["击杀统计来源"][0] == "本地累计"
    assert rows["阵亡统计来源"][0] == "保留明细"


def test_partial_import_retains_individual_measurements(tmp_path: Path) -> None:
    char = {
        "summary": {"totalDeaths": 0, "lastLogoutAt": 900},
        "serverProfile": {
            "statMap": {"98": "1，234", "107": "|cFFFF000012\u202f345|r"},
            "statSync": {"updatedAt": 500, "retainedAt": {"98": 0}},
        },
    }
    an = import_character(tmp_path, char)
    assert an.get_character_overview("A")["kpi_sources"]["quest_count"]["verified_at"] == ""
    char["serverProfile"] = {"statMap": {98: "1,500", 107: "1"}, "statSync": {"updatedAt": 400}}
    import_character(tmp_path, char)
    char["serverProfile"] = {"statMap": {107: "loading"}, "statSync": {"updatedAt": 700}}
    import_character(tmp_path, char)
    source = an.get_character_overview("A")["kpi_sources"]
    assert (source["quest_count"]["official"], source["quest_count"]["verified_at"]) == (1500, ts_to_iso(400))
    assert (source["total_kills"]["official"], source["total_kills"]["verified_at"]) == (12345, ts_to_iso(500))
    assert source["total_deaths"]["source"] == "tracked"
    char["serverProfile"] = {"statMap": {107: 0}, "statSync": {"updatedAt": 800}}
    import_character(tmp_path, char)
    assert an.get_character_overview("A")["kpis"]["total_kills"] == 0


def test_legacy_list_and_pre_upgrade_database(tmp_path: Path) -> None:
    char = {"serverProfile": {"updatedAt": 99, "statistics": [{"id": 60, "value": "77"}]}}
    an = import_character(tmp_path, char)
    with get_connection(an.db_path) as conn:
        conn.execute("DROP TABLE career_stats")
    an = ChronicleAnalytics(an.db_path)
    metric = an.get_character_overview("A")["kpi_sources"]["total_deaths"]
    assert metric["official"] == 77
    assert metric["verified_at"] == ""  # no statistic-specific timestamp
    import_character(tmp_path, {"summary": {"totalDeaths": 8, "lastLogoutAt": 110}})
    assert an.get_character_overview("A")["kpis"]["total_deaths"] == 77


@pytest.mark.parametrize("raw", ["--", "N/A", "12,34", "12 deaths", "9" * 100, 3.75, -2, True])
def test_bad_statistics_never_become_official_zero(tmp_path: Path, raw) -> None:
    an = import_character(tmp_path, {
        "summary": {"totalQuests": 23},
        "serverProfile": {"completedQuestsTotal": 900, "statMap": {98: raw}, "statSync": {"updatedAt": 10}},
    })
    overview = an.get_character_overview("A")
    assert overview["kpis"]["quest_count"] == 23
    assert overview["kpi_sources"]["quest_count"]["official"] is None
