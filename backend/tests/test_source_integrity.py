"""Regression tests for the SavedVariables -> sync -> dashboard boundary."""

from __future__ import annotations

import hashlib
import sqlite3
from pathlib import Path

import pytest
from watchdog.events import FileModifiedEvent, FileMovedEvent

from azeroth_chronicle import merger, sync
from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.db import get_connection, init_db, ts_to_iso
from azeroth_chronicle.lua_parser import LuaParseError, parse_saved_variables


def character(ts: int = 1_800_000_000) -> dict:
    return {
        "meta": {"name": "旅人", "classToken": "MAGE", "flavor": "forever"},
        "summary": {"lastLogoutAt": ts, "currentLevel": 21, "lastMoney": 4500},
        "sessions": [{"sessionId": "same-id", "loginAt": ts - 60, "activeSeconds": 60}],
        "zoneSessions": [{"a": ts - 60, "b": ts, "s": 60, "m": 1436, "z": "西部荒野", "l": 21}],
        "goldLedger": [{"t": ts - 15, "c": "quest", "d": 4500, "l": 21}],
    }


def save(path: Path, chars: dict) -> bytes:
    data = {"schemaVersion": 8, "addonVersion": "1.7.0", "characters": chars}
    raw = merger.dump_saved_variables(data).encode()
    path.write_bytes(raw)
    return raw


def test_parser_preserves_multibyte_decimal_escapes() -> None:
    assert parse_saved_variables(r'DB = {name="\230\151\133人"}')["DB"]["name"] == "旅人"


@pytest.mark.parametrize("text", [
    "a = {1 2}", "a = {n=1,n=2}", "a = {} --[[ incomplete",
    "a = 1e3000", "a = 1e-", "a = {} a = {}", r'a = "\999"',
])
def test_parser_rejects_corrupt_input(text: str) -> None:
    with pytest.raises(LuaParseError):
        parse_saved_variables(text)


@pytest.mark.parametrize("damaged", [
    b"", b"OtherDB = {}", b"ForeverTaleDB={characters={}}",
    b"ForeverTaleDB={characters={A={meta={name='\xff'}}}}",
    b"ForeverTaleDB={characters={A={meta={charGuid='B'}}}}",
    b"ForeverTaleDB={characters={A={goldLedger={false}}}}",
    b"ForeverTaleDB={characters={A={summary={}}},schemaVersion=999}",
    b"ForeverTaleDB={characters={A={summary={}}}}\nOtherDB={}",
])
def test_bad_source_never_replaces_good_files(tmp_path: Path, damaged: bytes) -> None:
    game = tmp_path / "ForeverTale.lua"
    repo = tmp_path / "sync"
    (repo / "snapshots").mkdir(parents=True)
    (repo / "merged").mkdir()
    snap, master = repo / "snapshots/pc.lua", repo / "merged/ForeverTale.lua"
    previous = save(snap, {"A": character()})
    master.write_bytes(previous)
    game.write_bytes(damaged)
    with pytest.raises(ValueError):
        merger.sync_multi_pc(repo, game, "pc", db_path=tmp_path / "db", force_while_running=True)
    assert snap.read_bytes() == master.read_bytes() == previous
    assert game.read_bytes() == damaged
    assert not game.with_suffix(".lua.bak").exists()


def test_failed_import_cannot_publish_merge(tmp_path: Path, monkeypatch) -> None:
    game = tmp_path / "ForeverTale.lua"
    repo = tmp_path / "sync"
    (repo / "snapshots").mkdir(parents=True)
    snapshot = repo / "snapshots/pc.lua"
    old = save(snapshot, {"A": character()})
    local = save(game, {"A": character(1_800_000_200)})

    def fail(*args, **kwargs):
        raise sqlite3.OperationalError("simulated disk full")

    monkeypatch.setattr(merger, "sync_lua_file", fail)
    with pytest.raises(sqlite3.OperationalError):
        merger.sync_multi_pc(repo, game, "pc", db_path=tmp_path / "db", force_while_running=True)
    assert game.read_bytes() == local
    assert snapshot.read_bytes() == old
    assert not (repo / "merged/ForeverTale.lua").exists()
    assert not list(repo.rglob(".ft-*"))


def test_auto_discovery_and_concurrent_writes(tmp_path: Path, monkeypatch) -> None:
    game = tmp_path / "ForeverTale.lua"
    repo = tmp_path / "sync"
    original = save(game, {"A": character()})
    monkeypatch.setattr(merger, "discover_saved_variables", lambda: [game, tmp_path / "other.lua"])
    with pytest.raises(RuntimeError, match="--lua-path"):
        merger.sync_multi_pc(repo, db_path=tmp_path / "db")
    assert game.read_bytes() == original

    def concurrent_save():
        save(game, {"B": character()})
        return False

    monkeypatch.setattr(merger, "is_wow_running", concurrent_save)
    result = merger.sync_multi_pc(repo, game, "pc", db_path=tmp_path / "db")
    assert not result["wrote_back"] and "变化" in result["skipped_reason"]
    assert set(merger.load_db_from_lua_file(game)["characters"]) == {"B"}
    merged = ChronicleAnalytics(tmp_path / "db").list_characters()[0]
    assert merged["source_kind"] == "merged"
    assert merged["source_sha256"] == hashlib.sha256((repo / "merged/ForeverTale.lua").read_bytes()).hexdigest()


def test_legacy_sibling_protected(tmp_path: Path) -> None:
    game = tmp_path / "ForeverTale.lua"
    previous = save(game, {"A": character()})
    legacy = tmp_path / "AzerothChronicle.lua"
    save(legacy, {"B": character()})
    with pytest.raises(RuntimeError, match="ForeverTale.lua"):
        merger.sync_multi_pc(tmp_path / "sync", legacy, db_path=tmp_path / "db", force_while_running=True)
    assert game.read_bytes() == previous


def test_provenance_stale_snapshot_and_atomic_import(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    raw = save(game, {"B": character()})
    sync.sync_lua_file(game, db)
    analytics = ChronicleAnalytics(db)
    source, = analytics.list_characters()
    assert source["source_kind"] == "savedvariables"
    assert source["source_sha256"] == hashlib.sha256(raw).hexdigest()
    assert source["schema_version"] == 8
    assert source["addon_version"] == "1.7.0"
    assert source["observed_at"] == ts_to_iso(1_800_000_000)
    assert source["imported_at"]

    save(game, {"A": character(), "B": character(1_799_999_990)})
    with pytest.raises(ValueError, match="早于"):
        sync.sync_lua_file(game, db)
    assert analytics.list_characters() == [source]  # A rolled back too

    wrong = character(1_800_000_100)
    wrong["meta"]["flavor"] = "classic_era"
    save(game, {"B": wrong})
    with pytest.raises(ValueError, match="游戏版本"):
        sync.sync_lua_file(game, db)
    assert analytics.list_characters() == [source]


def test_rollup_does_not_duplicate_old_detail_rows(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    char = character()
    save(game, {"A": char, "B": character()})
    sync.sync_lua_file(game, db)
    char["zoneSessions"][0].update(s=120, b=1_800_000_060)
    char["goldLedger"] = [{"t": 1_800_000_020, "d": 1000, "l": 21, "c": "quest"}]
    char["summary"]["rolledUpGold"] = {"byCat": {"quest": {"inc": 4500, "exp": 0}}}
    save(game, {"A": char})
    sync.sync_lua_file(game, db)
    sync.sync_lua_file(game, db)
    with get_connection(db) as conn:
        assert conn.execute("SELECT COUNT(*) FROM sessions").fetchone()[0] == 2
        assert conn.execute("SELECT SUM(active_seconds) FROM zone_sessions WHERE char_guid='A'").fetchone()[0] == 120
        assert conn.execute("SELECT SUM(delta_copper) FROM gold_ledger WHERE char_guid='A'").fetchone()[0] == 5500
        assert conn.execute("SELECT SUM(delta_copper) FROM gold_ledger WHERE char_guid='B'").fetchone()[0] == 4500

    char["summary"]["zoneTimeTotals"] = {"m:1436": {"m": 1436, "z": "西部荒野", "s": 120}}
    char["summary"]["lastLogoutAt"] += 360
    char["zoneSessions"] = []
    save(game, {"A": char})
    sync.sync_lua_file(game, db)
    assert ChronicleAnalytics(db).get_zone_footprint("A")["zones"][0]["seconds"] == 120


def test_session_key_migration_preserves_old_records(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    save(game, {"A": character()})
    sync.sync_lua_file(game, db)
    with get_connection(db) as conn:
        conn.executescript("""
            ALTER TABLE sessions RENAME TO v2;
            CREATE TABLE sessions AS SELECT * FROM v2;
            CREATE UNIQUE INDEX old_pk ON sessions(session_id);
            DROP TABLE v2;
        """)
    init_db(db)
    save(game, {"B": character()})
    sync.sync_lua_file(game, db)
    with get_connection(db) as conn:
        assert [tuple(r) for r in conn.execute("SELECT char_guid, active_seconds FROM sessions ORDER BY 1")] == [
            ("A", 60), ("B", 60),
        ]


def test_legacy_snapshot_and_demo_isolation(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    a = character()
    a["legacySnapshot"] = [{"id": 1, "name": "探索", "completed": True}]
    a["legacyUnlocks"] = [{"achievementId": 1, "name": "探索"}]
    save(game, {"A": a, "B": character()})
    sync.sync_lua_file(game, db)
    sync.seed_demo_data(db)
    analytics = ChronicleAnalytics(db)
    assert analytics.list_characters()[-1]["source_kind"] == "demo"
    report = analytics.get_legacy_progress("B")
    assert report["snapshot_guid"] is None
    assert report["summary"]["family_characters"] == 2
    assert report["summary"]["completed_challenges"] == 0
    assert [r["char_guid"] for r in report["family_contributions"]] == ["A"]
    assert analytics.get_legacy_progress("A")["snapshot_guid"] == "A"


def test_watch_handles_atomic_rename_and_final_flush(tmp_path: Path, monkeypatch) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    watcher = sync._SavedVarsHandler({game}, db)
    monkeypatch.setattr(sync.time, "sleep", lambda delay: None)
    game.write_text("ForeverTaleDB = {")
    watcher.on_modified(FileModifiedEvent(str(game)))
    save(game, {"A": character()})
    watcher.on_moved(FileMovedEvent("temporary.lua", str(game)))
    newer = character(1_800_000_080)
    newer["summary"]["lastMoney"] = 123456
    save(game, {"A": newer})
    watcher.on_modified(FileModifiedEvent(str(game)))
    assert ChronicleAnalytics(db).list_characters()[0]["last_money_copper"] == 123456


def test_multidevice_merge_tracks_each_metric_and_zero_independently() -> None:
    first = character(1_800_000_000)
    first["summary"].update(
        lastMoney=0, moneyVerifiedAt=1_799_999_995,
        totalPlayedSec=1300, levelPlayedSec=300, playedVerifiedAt=1_799_999_996,
    )
    first["serverProfile"] = {
        "statMap": {98: "34", 107: "18", 60: "7"},
        "statistics": [{"id": 98, "value": "34"}, {"id": 107, "value": "18"}, {"id": 60, "value": "7"}],
        "statSync": {"status": "ready", "attemptedAt": 100, "updatedAt": 100, "received": 3},
    }
    second = character(1_800_000_050)
    second["summary"].update(
        lastMoney=999, moneyVerifiedAt=1_799_999_900,
        totalPlayedSec=9999, levelPlayedSec=5000, playedVerifiedAt=1_799_999_800,
    )
    second["serverProfile"] = {
        "statMap": {98: "21", 107: "45", 60: "0"},
        "statistics": [{"id": 98, "value": "21"}, {"id": 107, "value": "45"}],
        "statSync": {"status": "partial", "attemptedAt": 200, "updatedAt": 200,
                     "retainedAt": {98: 75}, "retained": 1, "received": 2},
    }
    dbs = [{"characters": {"A": c}} for c in (first, second)]
    merged = merger.merge_saved_variables_dicts(dbs)
    a = merged["characters"]["A"]
    assert a["summary"]["lastMoney"] == 0
    assert a["summary"]["moneyVerifiedAt"] == 1_799_999_995
    assert a["summary"]["totalPlayedSec"] == 1300
    assert a["summary"]["levelPlayedSec"] == 300
    assert a["summary"]["playedVerifiedAt"] == 1_799_999_996
    profile = a["serverProfile"]
    assert profile["statMap"] == {98: "34", 107: "45", 60: "0"}
    assert profile["statistics"] == [{"id": 98, "value": "34"}, {"id": 107, "value": "45"}]
    assert profile["statSync"]["retainedAt"] == {98: 100}
    assert profile["statSync"]["retained"] == 1
    assert profile["statSync"]["received"] == 2
    assert merger.merge_saved_variables_dicts([merged, *dbs])["characters"]["A"]["serverProfile"] == profile


def test_multi_pc_rollup_does_not_restore_same_second_transactions() -> None:
    old = character()
    ts = old["goldLedger"][0]["t"]
    old["goldLedger"] *= 3  # 3 same-price vendor transactions in one second
    new = character(1_800_000_050)
    new["goldLedger"] = old["goldLedger"][-2:]
    new["summary"]["rolledUpGold"] = {"cutoffTs": ts, "count": 1, "byCat": {"quest": {"inc": 4500}}}
    dbs = [{"schemaVersion": 8, "characters": {"A": c}} for c in (old, new)]
    merged = merger.merge_saved_variables_dicts(dbs)
    assert len(merged["characters"]["A"]["goldLedger"]) == 2
    again = merger.merge_saved_variables_dicts([merged, *dbs])
    assert len(again["characters"]["A"]["goldLedger"]) == 2


def test_renumbered_event_ids_and_log_rotation(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    a = character()
    old = {"id": 1, "ts": 1_799_999_950, "victimName": "火焰", "honor": 100}
    a["pvpData"] = {"kills": [old]}
    a["milestones"] = [{"id": 1, "occurredAt": 1_799_999_980, "title": "第二条"}]
    save(game, {"A": a})
    sync.sync_lua_file(game, db)
    a["pvpData"]["kills"] = [
        {"id": 1, "ts": 1_799_999_900, "victimName": "寒冰", "honor": 220},
        {**old, "id": 2, "classToken": "MAGE"},
    ]
    a["milestones"] = [
        {"id": 1, "occurredAt": 1_799_999_965, "title": "第一条"},
        {**a["milestones"][0], "id": 2},
    ]
    save(game, {"A": a})
    sync.sync_lua_file(game, db)
    sync.sync_lua_file(game, db)
    with get_connection(db) as conn:
        assert [tuple(r) for r in conn.execute(
            "SELECT victim_name, honor, class_token FROM pvp_kills ORDER BY occurred_at"
        )] == [("寒冰", 220, ""), ("火焰", 100, "MAGE")]
        assert [r[0] for r in conn.execute("SELECT title FROM milestones ORDER BY occurred_at")] == ["第一条", "第二条"]


def test_missing_values_are_not_made_up(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    save(game, {"A": {"summary": {"totalPlayedSec": 4500}, "levelHistory": [{"level": 2}, {"level": 3}]}})
    sync.sync_lua_file(game, db)
    an = ChronicleAnalytics(db)
    assert an.list_characters()[0]["observed_at"] == ""
    overview = an.get_character_overview("A")
    assert overview["kpis"]["unique_zones"] == 0
    assert "零阵亡" not in str(overview)
    assert "1 张地图" not in str(overview)
    assert an.get_level_journey("A")["summary"]["calendar_span_days"] == 0


def test_ambiguous_character_and_unrecognized_mcp_legacy_do_not_fall_back(tmp_path: Path, monkeypatch) -> None:
    import json
    from azeroth_chronicle import mcp_server

    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    save(game, {"A": character(), "B": character()})
    sync.sync_lua_file(game, db)
    an = ChronicleAnalytics(db)
    assert an.resolve_char_guid("旅人") is None
    assert an.resolve_char_guid("旅") is None
    assert an.resolve_char_guid("A") == "A"
    monkeypatch.setattr(mcp_server, "DB_PATH", db)
    assert "error" in json.loads(mcp_server.get_legacy_progress(character="该角色不存在"))


def test_source_changes_during_import_roll_back(tmp_path: Path, monkeypatch) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    save(game, {"A": character()})
    original = sync.upsert_character_bundle

    def concurrent_edit(*args, **kwargs):
        result = original(*args, **kwargs)
        save(game, {"B": character()})
        return result

    monkeypatch.setattr(sync, "upsert_character_bundle", concurrent_edit)
    with pytest.raises(ValueError, match="发生变化"):
        sync.sync_lua_file(game, db)
    assert ChronicleAnalytics(db).list_characters() == []


def test_edited_and_deleted_notes_survive_other_device_and_import(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    a = character()
    ts = 1_799_999_900
    original = {"type": "custom_note", "id": 17, "occurredAt": ts, "title": "下次再来"}
    achievement = {"type": "achievement", "id": 18, "occurredAt": ts, "title": "下次再来"}
    a["milestones"] = [original, achievement]
    save(game, {"A": a})
    sync.sync_lua_file(game, db)
    edited = character(1_800_000_100)
    edited["milestones"] = [
        {"ty": "custom_note", "id": 17, "t": ts, "n": "已经回来", "editedAt": 1_800_000_060},
    ]
    save(game, {"A": edited})
    sync.sync_lua_file(game, db)

    # A device logging out later does not make its stale text newer.
    a["summary"]["lastLogoutAt"] = 1_800_000_150
    save(game, {"A": a})
    sync.sync_lua_file(game, db)
    an = ChronicleAnalytics(db)
    assert [r["title"] for r in an.get_milestones("A", "custom_note")] == ["已经回来"]
    sources = [{"schemaVersion": 8, "characters": {"A": c}} for c in (a, edited)]
    merged = merger.merge_saved_variables_dicts(sources)
    notes = [r for r in merged["characters"]["A"]["milestones"] if r.get("ty") == "custom_note"]
    assert notes == edited["milestones"]

    # A deletion is durable and scoped to that exact note.
    deleted = character(1_800_000_250)
    deleted["deletedNotes"] = {f"{ts}:17": 1_800_000_240}
    save(game, {"A": deleted})
    sync.sync_lua_file(game, db)
    a["summary"]["lastLogoutAt"] = 1_800_000_350
    save(game, {"A": a})
    sync.sync_lua_file(game, db)
    assert not an.get_milestones("A", "custom_note")
    assert len(an.get_milestones("A", "achievement")) == 1
    sources.append({"schemaVersion": 8, "characters": {"A": deleted}})
    again = merger.merge_saved_variables_dicts([merged, *sources])["characters"]["A"]
    assert again["milestones"] == [achievement]
    assert again["deletedNotes"] == deleted["deletedNotes"]


def test_colliding_note_ids_keep_stable_keys_and_pin(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    a, b = character(), character(1_800_000_200)
    a["milestones"] = [{"id": 8, "ty": "custom_note", "t": 101, "n": "第一条"}]
    b["milestones"] = [{"id": 8, "ty": "custom_note", "t": 102, "n": "第二条"}]
    b["summary"]["featuredQuoteId"] = 8
    inputs = [{"schemaVersion": 8, "characters": {"A": c}} for c in (a, b)]
    merged = merger.merge_saved_variables_dicts(inputs)
    c = merged["characters"]["A"]
    first, second = c["milestones"]
    assert first["id"] == 8
    assert second["id"] != 8 and second["noteKey"] == "102:8"
    assert c["summary"]["featuredQuoteId"] == second["id"]
    assert c["nextEventId"] > second["id"]
    assert merger.merge_saved_variables_dicts([merged, *inputs])["characters"]["A"]["milestones"] == [first, second]
    save(game, {"A": c})
    sync.sync_lua_file(game, db)
    c["deletedNotes"] = {"102:8": 1_800_000_300}
    c["milestones"] = [first]
    save(game, {"A": c})
    sync.sync_lua_file(game, db)
    assert [r["title"] for r in ChronicleAnalytics(db).get_milestones("A", "custom_note")] == ["第一条"]
    reconciled = merger.merge_saved_variables_dicts([merged, *inputs])["characters"]["A"]
    assert reconciled["milestones"] == [first]
    assert "featuredQuoteId" not in reconciled["summary"]


def test_bad_lifetime_sample_does_not_replace_a_verified_value() -> None:
    older, newer = character(), character(1_800_000_120)
    for char, ts, raw in ((older, 100, "1,240"), (newer, 200, "12?")):
        char["serverProfile"] = {
            "statMap": {98: raw},
            "statSync": {"status": "ready", "attemptedAt": ts, "updatedAt": ts, "received": 1},
        }
    merged = merger.merge_saved_variables_dicts([{"characters": {"A": c}} for c in (older, newer)])
    profile = merged["characters"]["A"]["serverProfile"]
    assert profile["statMap"][98] == "1,240"
    assert profile["statSync"]["retainedAt"][98] == 100
    assert profile["statSync"]["received"] == 0


def test_screenshot_matcher_does_not_guess_from_mtime_or_resolve_a_tie(tmp_path: Path) -> None:
    from datetime import datetime

    moment = datetime(2026, 12, 10, 9, 0).timestamp()
    (tmp_path / "unrelated.jpg").touch()
    (tmp_path / "WoWScrnShot_133026_090000.jpg").touch()  # Invalid month.
    assert sync._build_screenshot_matcher(tmp_path) is None
    first = tmp_path / "WoWScrnShot_121026_085959.jpg"
    first.touch()
    assert sync._build_screenshot_matcher(tmp_path)(moment) == str(first)
    (tmp_path / "WoWScrnShot_121026_090001.jpg").touch()
    assert sync._build_screenshot_matcher(tmp_path)(moment) == ""


def test_unique_idless_legacy_note_migrates_without_duplicate_or_resurrection(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    old, new = character(), character(1_800_000_100)
    old["milestones"] = [{"ty": "custom_note", "t": 100, "n": "旧文字"}]
    new["milestones"] = [
        {"id": 74, "noteKey": "100:0", "ty": "custom_note", "t": 100, "n": "新文字", "editedAt": 1_800_000_090},
    ]
    sources = [{"characters": {"A": c}} for c in (old, new)]
    merged = merger.merge_saved_variables_dicts(sources)
    assert merged["characters"]["A"]["milestones"] == new["milestones"]
    for c in (old, new):
        save(game, {"A": c})
        sync.sync_lua_file(game, db)
    an = ChronicleAnalytics(db)
    assert [r["title"] for r in an.get_milestones("A")] == ["新文字"]
    deleted = character(1_800_000_250)
    deleted["deletedNotes"] = {"100:0": 1_800_000_200}
    old["summary"]["lastLogoutAt"] = 1_800_000_300
    sources.append({"characters": {"A": deleted}})
    assert not merger.merge_saved_variables_dicts([merged, *sources])["characters"]["A"]["milestones"]
    for c in (deleted, old):
        save(game, {"A": c})
        sync.sync_lua_file(game, db)
    assert not an.get_milestones("A")


def test_idless_legacy_notes_sharing_a_second_are_not_conflated() -> None:
    a = character()
    a["milestones"] = [
        {"ty": "custom_note", "t": 100, "n": "甲"},
        {"ty": "custom_note", "t": 100, "n": "乙"},
    ]
    a["deletedNotes"] = {"100:0": 300}
    merged = merger.merge_saved_variables_dicts([{"characters": {"A": a}}])
    assert {n["n"] for n in merged["characters"]["A"]["milestones"]} == {"甲", "乙"}


def test_multiple_legacy_notes_use_client_id_allocation_before_sorting(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    old = character()
    old["nextEventId"] = 20
    old["milestones"] = [
        {"ty": "custom_note", "t": 106, "n": "旧首条"},
        {"ty": "custom_note", "t": 106, "n": "旧次条"},
        {"ty": "custom_note", "id": 43, "t": 108, "n": "已有 ID"},
    ]
    new = character(1_800_000_110)
    new["nextEventId"] = 46
    new["milestones"] = [
        {"ty": "custom_note", "t": 106, "id": 45, "n": "编辑次条", "editedAt": 1_800_000_050},
        old["milestones"][2],
    ]
    new["deletedNotes"] = {"106:44": 1_800_000_060}
    merged = merger.merge_saved_variables_dicts([{"characters": {"A": c}} for c in (old, new)])
    assert merged["characters"]["A"]["milestones"] == new["milestones"]
    for c in (old, new):
        save(game, {"A": c})
        sync.sync_lua_file(game, db)
    notes = ChronicleAnalytics(db).get_milestones("A", "custom_note")
    assert {r["title"] for r in notes} == {"编辑次条", "已有 ID"}


def test_copper_precision_and_rolled_entry_count(tmp_path: Path) -> None:
    game, db = tmp_path / "ForeverTale.lua", tmp_path / "db"
    char = character()
    char["goldLedger"][0]["d"] = 1
    char["summary"]["lastMoney"] = 1
    bucket = {"inc": 30, "exp": 9, "cnt": 12}
    char["summary"]["rolledUpGold"] = {"byCat": {"quest": bucket}}
    save(game, {"A": char})
    for _ in range(2):
        sync.sync_lua_file(game, db)
    reader = ChronicleAnalytics(db)
    row = reader.get_gold_analytics("A")["by_category"][0]
    assert row["income_gold"] == 0.0031 and row["expense_gold"] == 0.0009
    assert row["tx_count"] == 13
    assert reader.get_character_overview("A")["kpis"]["gold_balance"] == 0.0001
    del bucket["cnt"]
    save(game, {"A": char})
    sync.sync_lua_file(game, db)
    assert reader.get_gold_analytics("A")["by_category"][0]["tx_count"] is None


def test_writeback_preserves_existing_game_backup_separately(tmp_path: Path) -> None:
    game, repo = tmp_path / "ForeverTale.lua", tmp_path / "sync"
    old = save(game.with_suffix(".lua.bak"), {"B": character()})
    original = save(game, {"A": character()})
    result = merger.sync_multi_pc(repo, game, "pc", db_path=tmp_path / "db", force_while_running=True)
    assert result["wrote_back"] and game.with_suffix(".lua.bak").read_bytes() == original
    assert [p.read_bytes() for p in (repo / "backups/pc/previous").glob("*.lua")] == [old]
    assert set(merger.load_db_from_lua_file(game)["characters"]) == {"A"}
