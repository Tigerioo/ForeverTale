"""Time Mirror must preserve one real loadout per level across device sync."""

from pathlib import Path

from azeroth_chronicle.db import get_connection, init_db, ts_to_iso
from azeroth_chronicle.merger import dump_saved_variables, merge_saved_variables_dicts
from azeroth_chronicle.saved_variables import latest_char_timestamp, parse_journal
from azeroth_chronicle.sync import sync_lua_file


def save(**fields):
    return {"schemaVersion": 8, "characters": {"A": {"meta": {"name": "旅人"}, **fields}}}


def merge(*dbs):
    return merge_saved_variables_dicts(list(dbs))["characters"]["A"]


def snap(ts, slots, **extra):
    return {"source": "live", "ts": ts, "slots": slots, **extra}


def test_legacy_full_set_beats_partial_newer_capture_and_backfill():
    slots = {
        1: {"itemId": 501, "quality": 0, "ilvl": 20},
        4: {"itemId": 504, "quality": 1, "ilvl": 1},
        8: {"itemId": 508, "quality": 3, "ilvl": 21},
        16: {"itemId": 516, "ilvl": 28},
        19: {"itemId": 519, "quality": 6, "ilvl": 99},
    }
    full = save(levelSnapshots={21: snap(200, slots, slotCount=1, qualityCounts=[10], goldCopper=0)})
    broken = save(levelSnapshots={21: snap(500, {1: {"itemId": 601}}, slotCount=19, complete=True,
                                          zone="错误地点", goldCopper=900)})
    partial = save(levelSnapshots={21: snap(600, {3: {"itemId": 703}})})
    missing = save(levelSnapshots={21: {"source": "live", "ts": 650, "complete": True}})
    backfill = save(levelSnapshots={21: snap(1000, {i: {"itemId": 800 + i} for i in range(1, 20)},
                                                 source="backfill")})
    for records in ([full, broken, partial, missing, backfill], [backfill, missing, partial, broken, full]):
        result = merge(*records)["levelSnapshots"][21]
        assert result["slotCount"] == 5
        assert result["ts"] == 200 and result["goldCopper"] == 0 and "zone" not in result
        assert result["qualityCounts"] == {0: 1, 1: 1, 3: 1, 5: 1}
        assert result["avgIlvl"] == 23 and result["ilvlCount"] == 3
        assert list(result["slots"]) == [1, 4, 8, 16, 19]
        assert result["slots"][16]["slotId"] == 16
        assert "quality" not in result["slots"][16]
    assert latest_char_timestamp(backfill["characters"]["A"]) == 0


def test_explicit_nil_slot_in_a_client_array_is_not_a_truncated_snapshot():
    slots = [{"itemId": 100 + sid, "slotId": sid} for sid in range(1, 18)]
    slots[13] = None  # the second trinket slot is empty
    current = save(levelSnapshots={37: snap(200, slots, complete=True, slotCount=16)})
    older = save(levelSnapshots={37: snap(100, [{"itemId": sid} for sid in range(1, 18)])})
    result = merge(current, older)["levelSnapshots"][37]
    assert result["complete"] and result["slotCount"] == 16
    assert 14 not in result["slots"] and result["slots"][17]["itemId"] == 117


def test_complete_replacement_can_remove_slots_but_never_borrows_another_level_or_timestamp():
    first = save(levelSnapshots={1: snap(10, {1: {"itemId": 100, "quality": 0}})})
    _, first = parse_journal(dump_saved_variables(first).encode())
    assert isinstance(first["characters"]["A"]["levelSnapshots"], list)
    old = save(levelSnapshots={2: snap(50, {11: {"itemId": 1}, 12: {"itemId": 2}, 16: {"itemId": 3}},
                                      zone="旧区域", goldCopper=500, complete=True)})
    verified = save(levelSnapshots={2: snap(100, {11: {"itemId": 4}}, complete=True, goldCopper=0)})
    stale = save(levelSnapshots=[snap(90, {11: {"itemId": 5}, 16: {"itemId": 6}}, level=2, complete=True)],
                 summary={"lastLogoutAt": 500})
    unverified = save(levelSnapshots={2: snap(110, {11: {"itemId": 7}})})
    result = merge(first, old, verified, stale, unverified)
    for _ in range(2):
        assert set(result["levelSnapshots"]) == {1, 2}
        one, two = result["levelSnapshots"].values()
        assert one["ts"] == 10 and one["slots"][1]["itemId"] == 100
        assert one["qualityCounts"][0] == 1
        assert two["ts"] == 100 and two["complete"] is True
        assert "zone" not in two and two["goldCopper"] == 0
        assert two["slots"] == {11: {"slotId": 11, "itemId": 4}}
        _, parsed = parse_journal(dump_saved_variables(save(**result)).encode())
        result = merge(parsed, first, old, stale, unverified)


def test_catalog_level_boundaries_and_gear_changes_roundtrip(tmp_path: Path):
    early = save(
        levelHistory=[{"id": 1, "level": 17, "reachedAt": 120, "levelPlayedSec": 50, "zone": "湖畔镇"}],
        gearCatalog={100: {"itemId": 100, "name": "戒指", "slotId": 11, "slotName": "戒指",
                           "firstSeenAt": 80, "lastSeenAt": 145, "firstLevel": 15, "firstZone": "闪金镇",
                           "minLevel": 16, "maxLevel": 17, "quality": 0, "originType": "quest"}},
    )
    later = save(
        levelHistory=[{"id": 1, "level": 17, "reachedAt": 160, "levelPlayedSec": 500, "zone": "其他区域"}],
        gearCatalog={100: {"id": 100, "n": "戒指", "fs": 160, "ls": 300, "fl": 17, "ml": 19, "fz": "其他区域"}},
    )
    incomplete = save(gearCatalog={100: {"id": 100, "n": "戒指", "kw": 5}}, summary={"lastLogoutAt": 400})
    equip = {"id": 1, "slotId": 11, "slotName": "戒指", "itemId": 100, "name": "戒指", "itemLevel": 14,
             "prevItemId": 0, "level": 17, "quality": 0, "occurredAt": 140}
    clear = {**equip, "itemId": 0, "itemLevel": 0, "prevItemId": 100, "unequipped": True, "name": ""}
    changes = [equip, clear, equip, {**equip, "slotId": 12}]
    early["characters"]["A"]["gearHistory"] = changes
    assert latest_char_timestamp(later["characters"]["A"]) == 300
    merged = merge(early, later, incomplete, early)
    assert len(merged["gearHistory"]) == 4
    assert [g["itemId"] for g in merged["gearHistory"]] == [100, 0, 100, 100]
    assert merged["gearHistory"][1]["unequipped"] is True
    assert merged["levelHistory"][0]["reachedAt"] == 120
    assert merged["levelHistory"][0]["zone"] == "湖畔镇"
    item = merged["gearCatalog"][100]
    assert (item["sl"], item["fl"], item["mn"], item["ml"], item["q"]) == (11, 15, 16, 19, 0)
    assert (item["fs"], item["ls"], item["fz"], item["ot"]) == (80, 300, "闪金镇", "quest")
    assert "slotId" not in item and "firstLevel" not in item

    db, source = tmp_path / "local.sqlite", tmp_path / "ForeverTale.lua"
    for data in (later, save(**merged), incomplete, save(**merged)):
        source.write_text(dump_saved_variables(data), encoding="utf-8")
        sync_lua_file(source, db)
    with get_connection(db) as conn:
        rec = conn.execute("SELECT * FROM gear_catalog").fetchone()
        assert (rec["slot_id"], rec["first_level"], rec["min_level"], rec["max_level"]) == (11, 15, 16, 19)
        assert (rec["first_seen_at"], rec["last_seen_at"]) == (ts_to_iso(80), ts_to_iso(300))
        assert rec["quality"] == 0 and rec["first_zone"] == "闪金镇"
        rows = conn.execute("SELECT * FROM gear_history ORDER BY source_id").fetchall()
        assert len(rows) == 4 and [r["slot_id"] for r in rows] == [11, 11, 11, 12]
        assert not rows[0]["unequipped"] and rows[0]["prev_item_id"] == 0 and rows[0]["item_level"] == 14
        assert rows[1]["unequipped"] and rows[1]["prev_item_id"] == 100
        level = conn.execute("SELECT * FROM level_history").fetchone()
        assert (level["reached_at"], level["zone_name"]) == (ts_to_iso(120), "湖畔镇")


def test_migrate_gear_history_in_place(tmp_path: Path):
    db, source = tmp_path / "old.sqlite", tmp_path / "ForeverTale.lua"
    with get_connection(db) as conn:
        conn.executescript("""
            CREATE TABLE gear_history (
                char_guid TEXT, source_id INTEGER, occurred_at TEXT, level INTEGER,
                zone_name TEXT, slot_name TEXT, item_id INTEGER, name TEXT,
                quality INTEGER, equip_type TEXT, prev_name TEXT, prev_sec INTEGER,
                PRIMARY KEY (char_guid, source_id)
            );
        """)
        conn.execute("""INSERT INTO gear_history (char_guid, source_id, occurred_at, slot_name, item_id)
                        VALUES ('A', 99, ?, '主手', 200)""", (ts_to_iso(500),))
    init_db(db)
    item = {"slotId": 16, "slotName": "主手", "itemId": 200, "prevItemId": 0, "occurredAt": 500}
    source.write_text(dump_saved_variables(save(gearHistory=[item])), encoding="utf-8")
    sync_lua_file(source, db)
    with get_connection(db) as conn:
        records = conn.execute("SELECT source_id, slot_id, prev_item_id FROM gear_history").fetchall()
        assert [tuple(r) for r in records] == [(99, 16, 0)]
