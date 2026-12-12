"""Only the current attribution of a death belongs in the rival ledger."""

from pathlib import Path

from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.db import get_connection, init_db
from azeroth_chronicle.merger import dump_saved_variables, merge_saved_variables_dicts
from azeroth_chronicle.saved_variables import latest_char_timestamp
from azeroth_chronicle.sync import sync_lua_file


def death(**kw) -> dict:
    return {"t": 100, "m": 1436, "l": 23, "z": "西部荒野", **kw}


def snapshot(rows: list[dict], rivals=None, logout=200, **extra) -> dict:
    return {
        "schemaVersion": 8,
        "characters": {
            "A": {
                "meta": {"name": "旅人"}, "summary": {"lastLogoutAt": logout},
                "deathRecords": rows, "rivals": rivals or {}, **extra,
            }
        },
    }


def test_reassign_and_undo_keep_only_historical_deaths() -> None:
    old = snapshot(
        [{"diedAt": 100, "mapId": 1436, "level": 23, "killerName": "野狼",
          "subzone": "哨兵岭", "x": 0.23, "killingSpell": "撕咬"}],
        {"anna": {"name": "Anna", "deaths": 3, "kills": 2}}, logout=600,
    )
    old["characters"]["B"] = {"meta": {"name": "同伴"}, "deathRecords": [death(k="熊")]}
    first = snapshot(
        [death(k="Anna", rivalSource="manual", rivalUpdatedAt=300, rivalKey="anna",
               rivalOriginalKiller="野狼")],
        {"anna": {"name": "Anna", "deaths": 4, "kills": 2}},
    )
    corrected = snapshot(
        [death(k="Bob", rivalSource="manual", rivalUpdatedAt=400, rivalKey="bob",
               rivalOriginalKiller="野狼")],
        {"bob": {"name": "Bob", "deaths": 1}, "anna": {"name": "Anna", "deaths": 3, "kills": 2}},
    )
    merged = merge_saved_variables_dicts([corrected, first, old])
    char = merged["characters"]["A"]
    assert len(char["deathRecords"]) == char["summary"]["totalDeaths"] == 1
    row = char["deathRecords"][0]
    assert (row["k"], row["sz"], row["x"], row["sp"]) == ("Bob", "哨兵岭", 0.23, "撕咬")
    assert char["rivals"]["anna"]["deaths"] == 3
    assert char["rivals"]["bob"]["deaths"] == 1
    assert merged["characters"]["B"]["deathRecords"] == [death(k="熊")]

    undo = snapshot([death(k="野狼", rivalUpdatedAt=500)])
    assert latest_char_timestamp(undo["characters"]["A"]) == 500
    for _ in range(2):
        merged = merge_saved_variables_dicts([merged, undo, first, corrected, old])
        char = merged["characters"]["A"]
        assert char["deathRecords"] == [death(k="野狼", rivalUpdatedAt=500, sz="哨兵岭", x=0.23, sp="撕咬")]
        assert set(char["rivals"]) == {"anna"}
        assert (char["rivals"]["anna"]["deaths"], char["rivals"]["anna"]["kills"]) == (3, 2)


def test_distinct_deaths_and_removal_survive_repeated_merge() -> None:
    player = death(k="Anna", rivalSource="player", rivalUpdatedAt=101, rivalKey="anna")
    old = snapshot(
        [player, death(m=1437, k="熊"), death(l=24, rivalSource="anonymous", rivalHint="Bob")],
        {"anna": {"name": "Anna", "deaths": 3, "manual": True, "lastSeenAt": 690}},
        logout=700,
    )
    removed = snapshot([{**player, "rivalRemoved": True, "rivalUpdatedAt": 150}])
    for _ in range(2):
        removed = merge_saved_variables_dicts([removed, old])
        char = removed["characters"]["A"]
        assert len(char["deathRecords"]) == 3
        assert char["deathRecords"][0]["rivalRemoved"] and char["deathRecords"][0]["k"] == "Anna"
        assert not char["rivals"]
    later = snapshot(
        [{**player, "t": 800, "rivalUpdatedAt": 801}],
        {"anna": {"name": "Anna", "deaths": 1, "lastSeenAt": 800}},
    )
    char = merge_saved_variables_dicts([old, removed, later])["characters"]["A"]
    assert char["rivals"]["anna"]["deaths"] == 1
    assert len(char["deathRecords"]) == 4


def test_sqlite_reimport_revisions_and_unknowns(tmp_path: Path) -> None:
    path, db = tmp_path / "ForeverTale.lua", tmp_path / "local.sqlite"
    analytics = ChronicleAnalytics(db)

    def write(rows, logout, **extra):
        path.write_text(dump_saved_variables(snapshot(rows, logout=logout, **extra)), encoding="utf-8")
        sync_lua_file(path, db)
        with get_connection(db) as conn:
            records = conn.execute("SELECT * FROM death_records WHERE char_guid = 'A'").fetchall()
            assert len(records) == 1
            return records[0]

    unknown = death(rivalSource="unknown", rivalHint="Anna", rivalUpdatedAt=101)
    row = write([unknown], 110)
    assert not row["killer_name"] and not analytics.get_character_overview("A")["top_nemesis"]
    named = death(k="Anna", rivalSource="manual", rivalUpdatedAt=120, rivalKey="anna")
    row2 = write([named, unknown], 125, combatStats={"2026-11-18|23|1436|120|Anna|normal": 6})
    assert row2["source_id"] == row["source_id"]
    assert analytics.get_nemesis_and_kills("A")["nemesis"][0]["revenge_kills"] == 0
    # Simulate a second historical spelling left behind by an older importer.
    with get_connection(db) as conn:
        conn.execute("""
            INSERT INTO death_records (char_guid, source_id, died_at, map_id, level, killer_name)
            SELECT char_guid, source_id + 1, died_at, map_id, level, 'Ann' FROM death_records
        """)
    kills = [{"victimName": "Anna", "ts": 126}, {"victimName": "Anna", "ts": 127, "isBg": True}]
    write([named], 130, pvpData={"kills": kills})
    assert analytics.get_character_overview("A")["top_nemesis"]["revenge_kills"] == 1
    corrected = death(k="Bob", rivalSource="manual", rivalUpdatedAt=140, rivalKey="bob")
    assert write([corrected], 150)["killer_name"] == "Bob"
    removed = {**corrected, "rivalRemoved": True, "rivalUpdatedAt": 160}
    write([removed], 170)
    stale = write([corrected], 180)
    assert stale["rival_removed"] and stale["killer_name"] == "Bob"
    assert not analytics.get_nemesis_and_kills("A")["nemesis"]

    undo = death(rivalSource="anonymous", rivalUpdatedAt=200, rivalHint="Bob")
    write([undo], 210)
    stale = write([named], 220)
    assert (stale["rival_updated_at"], stale["killer_name"], stale["rival_key"]) == (200, "", "")
    assert not analytics.get_character_overview("A")["top_nemesis"]
    write([death(k="野狼", rivalUpdatedAt=230)], 240)
    assert not analytics.get_nemesis_and_kills("A")["nemesis"]


def test_migrate_previous_sqlite_names_without_guessing_players(tmp_path: Path) -> None:
    db = tmp_path / "old.sqlite"
    with get_connection(db) as conn:
        conn.executescript("""
            CREATE TABLE death_records (
                char_guid TEXT, source_id INTEGER, died_at TEXT, level INTEGER, map_id INTEGER,
                killer_name TEXT, zone_name TEXT, PRIMARY KEY (char_guid, source_id)
            );
            INSERT INTO death_records VALUES
                ('A', 1, 't1', 23, 1436, '未知敌人', '荒野'),
                ('A', 2, 't1', 23, 1436, '狼', '荒野'),
                ('A', 3, 't2', 23, 1436, '未知敌人', '荒野'),
                ('B', 1, 't1', 23, 1436, '熊', '荒野');
        """)
    init_db(db)
    analytics = ChronicleAnalytics(db)
    with get_connection(db) as conn:
        rows = conn.execute("SELECT killer_name, rival_key FROM death_records ORDER BY char_guid, source_id")
        assert [tuple(r) for r in rows] == [("狼", ""), ("", ""), ("熊", "")]
    assert analytics.get_nemesis_and_kills("A")["nemesis"][0]["killer_name"] == "狼"
