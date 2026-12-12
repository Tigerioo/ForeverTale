"""Spendable cash, transaction size and lifetime income are distinct measurements."""

from pathlib import Path

from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.db import get_connection, ts_to_iso
from azeroth_chronicle.gold import parse_money
from azeroth_chronicle.merger import dump_saved_variables, merge_saved_variables_dicts
from azeroth_chronicle.saved_variables import parse_journal
from azeroth_chronicle.sync import sync_lua_file


def save(summary=None, rows=None, **kw):
    return {"schemaVersion": 8, "characters": {"A": {
        "meta": {"name": "旅人"}, "summary": summary or {}, "goldLedger": rows or [], **kw,
    }}}


def merge(*dbs):
    return merge_saved_variables_dicts(list(dbs))["characters"]["A"]


def archived(amount, count, cutoff=100, cat="quest"):
    return {"totalIn": amount, "count": count, "cutoffTs": cutoff,
            "byCat": {cat: {"inc": amount, "cnt": count}}}


def test_peak_keeps_valid_earliest_metadata_from_the_same_observation():
    early = save({"currentLevel": 50, "highestGoldSeen": 2000, "highestGoldAt": 100, "highestGoldLevel": 3},
                 [{"recordedAt": 50, "deltaCopper": 1, "balanceCopper": 2000, "level": 2}])
    late = save({"lastLogoutAt": 900, "currentLevel": 60, "lastMoney": 500, "highestGoldSeen": 600,
                 "highestGoldAt": 20, "highestGoldLevel": 1},
                [{"t": 40, "d": 5000000, "b": 2000, "l": 1}, {"t": 60, "d": -10, "b": 1990}])
    for group in ([early, late], [late, early]):
        s = merge(*group)["summary"]
        assert (s["highestGoldSeen"], s["highestGoldLevel"], s["highestGoldAt"]) == (2000, 1, 40)
        assert s["lastMoney"] == 500
    legacy = save({"peakMoneyCopper": 2500, "currentLevel": 60, "lastMoney": 2500, "moneyVerifiedAt": 999})
    s = merge(early, late, legacy)["summary"]
    assert s["highestGoldSeen"] == 2500 and "highestGoldAt" not in s and "highestGoldLevel" not in s
    s = merge(late, save({"lastMoney": 3000, "currentLevel": 60, "moneyVerifiedAt": 1000}))["summary"]
    assert s["highestGoldSeen"] == 3000 and "highestGoldAt" not in s and "highestGoldLevel" not in s


def test_official_peak_is_a_strict_coin_stat_not_earnings_or_texture_dimensions():
    texture = (r"1,234|TInterface\MoneyFrame\UI-GoldIcon:0:0:2:0|t "
               r"89|TInterface\MoneyFrame\UI-SilverIcon:0|t 6|TInterface\MoneyFrame\UI-CopperIcon:0|t")
    assert parse_money(texture) == 12348906
    for invalid in (texture + " ???", "--", True, 1.5, "12.4", "1,0", "5|TInterface\\Other:0|t"):
        assert parse_money(invalid) is None
    old = save({"highestGoldSeen": 80, "highestGoldAt": 12, "highestGoldLevel": 9},
               serverProfile={"statMap": {334: texture, 328: "99999999999"}, "updatedAt": 100})
    new = save(serverProfile={"statMap": {"334": texture + " ignored"}, "updatedAt": 200})
    s = merge(old, new)["summary"]
    assert s["highestGoldSeen"] == 12348906
    assert "highestGoldAt" not in s and "highestGoldLevel" not in s
    assert merge(save(serverProfile={"statistics": [{"id": 334, "value": "1,200"}]}))["summary"]["highestGoldSeen"] == 1200


def test_snapshot_and_archived_balances_exclude_backfill_and_income():
    r = {"totalIn": 500000, "byCat": {"quest": {"inc": 500000}}, "byLevel": {1: 1000, 2: {"income": 500000}},
         "topIncome": {"a": 500000, "t": 30, "l": 2}}
    a = save({"rolledUpGold": r}, levelSnapshots={5: {"source": "backfill", "ts": 1, "goldCopper": 700000}})
    s = merge(a)["summary"]
    assert (s["highestGoldSeen"], s["highestGoldLevel"]) == (1000, 1) and "highestGoldAt" not in s
    b = save(levelSnapshots=[{"source": "live", "ts": 60, "goldCopper": 1250}])
    s = merge(a, b)["summary"]
    assert (s["highestGoldSeen"], s["highestGoldLevel"], s["highestGoldAt"]) == (1250, 1, 60)


def test_rollup_distinguishes_cumulative_amounts_from_a_later_smaller_balance():
    first = archived(100, 1, 50)
    first.update(byLevel=[100], dayNet={"today": 100}, topIncome={"a": 100, "l": 1, "t": 40, "z": "森林"})
    second = archived(120, 1, 60, "vendor")
    second.update(byLevel={1: 10}, dayNet={"today": 10}, topIncome={"a": 120, "l": 2, "t": 55, "c": "vendor"})
    snapshots = [save({"rolledUpGold": r}) for r in (first, second)]
    for _ in range(2):
        merged = merge_saved_variables_dicts(snapshots)
        r = merged["characters"]["A"]["summary"]["rolledUpGold"]
        assert (r["totalIn"], r["count"]) == (220, 2)
        assert r["byLevel"][1] == r["dayNet"]["today"] == 10
        assert r["topIncome"] == second["topIncome"]
        assert merged["characters"]["A"]["summary"]["highestGoldSeen"] == 100
        _, parsed = parse_journal(dump_saved_variables(merged).encode())
        snapshots.append(parsed)


def test_legacy_same_second_and_burst_merges_do_not_reintroduce_archived_money():
    event = {"t": 100, "c": "quest", "d": 100, "b": 200}
    old = save({"rolledUpGold": archived(100, 1)}, [event])
    new = save({"rolledUpGold": archived(200, 2)})
    assert merge(old, new)["goldLedger"] == []
    old = save(rows=[event])
    new = save({"rolledUpGold": archived(100, 1, 0)})
    assert merge(old, new)["goldLedger"] == []
    rows = [{"t": 200, "c": "loot", "d": 30, "b": 230}, {"t": 201, "c": "loot", "d": 40, "b": 270}]
    burst = {**rows[-1], "d": 70}
    assert merge(save(rows=rows), save(rows=[burst]))["goldLedger"] == rows
    # Old clients sometimes coalesced across a sale and omitted the map ID.
    detailed = [{**rows[0], "m": 40}, {"t": 201, "d": -10, "b": 220, "c": "vendor"},
                {**rows[1], "t": 202, "m": 40, "b": 260}]
    combined = {"t": 202, "c": "loot", "d": 70, "b": 260}
    assert merge(save(rows=[combined]), save(rows=detailed))["goldLedger"] == detailed
    broken = [detailed[0], {**detailed[1], "b": 71}, detailed[2]]
    unresolved = merge(save(rows=[combined]), save(rows=broken))
    assert len(unresolved["goldLedger"]) == 4 and unresolved["summary"]["rolledUpGold"]["unverified"]
    ambiguous = merge(save(rows=[event, {**event, "t": 99, "d": 150}]),
                      save({"rolledUpGold": archived(300, 3)}, [{**event, "t": 110, "d": 40}]))
    assert ambiguous["summary"]["rolledUpGold"]["unverified"] is True
    assert len(ambiguous["goldLedger"]) == 3


def test_reader_keeps_peak_after_compaction_and_does_not_make_up_zero(tmp_path: Path):
    db, source = tmp_path / "local.sqlite", tmp_path / "ForeverTale.lua"
    reader = ChronicleAnalytics(db)
    def ingest(data):
        source.write_text(dump_saved_variables(data), encoding="utf-8")
        sync_lua_file(source, db)
        return reader.get_gold_analytics("A")

    initial = ingest(save({"lastMoney": 70, "currentLevel": 50}, [
        {"t": 110, "d": 10000, "l": 5},
        {"t": 120, "d": 1, "l": 6, "b": 0},
        {"t": 130, "d": -30, "l": 7, "b": 70000},
    ], levelSnapshots={8: {"source": "live", "goldCopper": 10000, "ts": 150}}))
    assert [(r["level"], r["balance_gold"]) for r in initial["net_worth_by_level"]] == [(6, 0), (7, 7), (8, 1)]
    assert initial["peak_balance"] == {"balance_copper": 70000, "balance_gold": 7, "level": 7, "recorded_at": ts_to_iso(130)}
    roll = {**archived(9999999, 3, 200), "unverified": True, "byLevel": {4: 400}}
    latest = ingest(save({"rolledUpGold": roll}))
    assert latest["peak_balance"] == initial["peak_balance"] and latest["unverified"]
    assert latest["net_worth_by_level"][0]["level"] == 4
    with get_connection(db) as conn:
        assert conn.execute("SELECT COUNT(*) FROM gold_ledger WHERE source_id>0").fetchone()[0] == 0
    official = ingest(save({"lastLogoutAt": 300}, serverProfile={"statMap": {334: "80000"}}))
    assert official["peak_balance"] == {"balance_copper": 80000, "balance_gold": 8, "level": None, "recorded_at": None}


def test_legacy_and_summary_archive_paths_reconcile_once():
    old = save(rolledUpGold={"byCategory": {"quest": {"income": 95, "count": 1}}, "cutoffTs": 110})
    new = save({"rolledUpGold": archived(15, 1, 120, "vendor")})
    combined = merge(old, new)
    for _ in range(2):
        result = combined["summary"]["rolledUpGold"]
        assert result == combined["rolledUpGold"]
        assert result["totalIn"] == 110 and result["count"] == 2
        assert result["byCat"]["quest"]["inc"] == 95
        combined = merge(save(**combined), old, new)


def test_upgrade_keeps_positive_balances_without_reclassifying_legacy_placeholders(tmp_path: Path):
    db, source = tmp_path / "old.sqlite", tmp_path / "ForeverTale.lua"
    rows = [{"t": 100, "d": 400, "l": 1}, {"t": 110, "d": -50, "b": 350, "l": 2}]
    source.write_text(dump_saved_variables(save({"lastMoney": 340}, rows)), encoding="utf-8")
    sync_lua_file(source, db)
    with get_connection(db) as conn:
        conn.executescript("""
            DROP TABLE gold_balance_peaks;
            ALTER TABLE gold_ledger DROP COLUMN balance_known;
            ALTER TABLE characters DROP COLUMN gold_unverified;
        """)
    for _ in range(2):
        data = ChronicleAnalytics(db).get_gold_analytics("A")
        assert data["peak_balance"]["balance_copper"] == 350
        assert data["peak_balance"]["recorded_at"] == ts_to_iso(110)
        assert [r["level"] for r in data["net_worth_by_level"]] == [2]


def test_old_unknown_gear_date_does_not_block_gold_import(tmp_path: Path):
    db, source = tmp_path / "local.sqlite", tmp_path / "ForeverTale.lua"
    sample = {"a": 80, "l": 4, "t": 95, "c": "vendor"}
    archive = {"totalOut": 400, "count": 5, "topExpenses": [sample] * 5, "cutoffTs": 95}
    character = save({"lastMoney": 120, "lastLogoutAt": 110, "rolledUpGold": archive},
                     [{"t": 100, "b": 120, "l": 6, "d": 20}],
                     gearCatalog={42: {"itemId": 42, "firstSeenAt": 10**12}})
    source.write_text(dump_saved_variables(character), encoding="utf-8")
    sync_lua_file(source, db)
    result = ChronicleAnalytics(db).get_gold_analytics("A")
    assert result["peak_balance"]["balance_copper"] == 120 and result["unverified"]
    assert [e["spent_gold"] for e in result["biggest_expenses"]] == [0.008]
    assert sum(r["expense_gold"] for r in result["by_category"]) == 0.04
    assert "firstSeenAt" not in merge(character, character)["gearCatalog"][42]
    with get_connection(db) as conn:
        assert conn.execute("SELECT first_seen_at FROM gear_catalog").fetchone()[0] == ""
        assert conn.execute("SELECT observed_at FROM character_sources").fetchone()[0] == ts_to_iso(110)


def test_duplicate_receipt_requires_balance_evidence_and_real_repeats_survive(tmp_path: Path):
    db, source = tmp_path / "db", tmp_path / "ForeverTale.lua"
    rows = [
        {"t": 80, "d": 100, "b": 100},
        {"t": 90, "d": -10, "b": 90, "c": "repair", "l": 2},
        {"recordedAt": 90, "deltaCopper": -10, "balanceCopper": 90,
         "category": "repair", "mapId": 123, "level": 2},
        {"t": 90, "d": -10, "b": 80, "c": "repair", "l": 2},
    ]
    state = save(rows=rows)
    resolved = merge(state, state)["goldLedger"]
    assert resolved == [rows[0], rows[2], rows[3]]
    source.write_text(dump_saved_variables(state), encoding="utf-8")
    sync_lua_file(source, db)
    report = ChronicleAnalytics(db).get_gold_analytics("A")
    repair = next(c for c in report["by_category"] if c["category"] == "repair")
    assert repair["tx_count"] == 2 and repair["expense_gold"] == 0.002
    assert len(merge(save(rows=rows[1:]))["goldLedger"]) == 3


def test_archived_zero_does_not_return_on_sync():
    old = save(rows=[{"t": 1, "d": 0, "b": 0}, {"t": 2, "d": 100, "c": "quest", "b": 100}])
    new = save({"rolledUpGold": archived(100, 2, 2)})
    assert not merge(new, old)["goldLedger"]
    new = save({"rolledUpGold": archived(100, 1, 2)})
    assert merge(new, old)["goldLedger"] == [{"t": 1, "d": 0, "b": 0}]


def test_separate_devices_preserve_distinct_same_second_payments():
    first = {"t": 100, "c": "repair", "d": -10, "b": 90}
    second = {**first, "b": 80}
    a, b = save(rows=[first]), save(rows=[second])
    merged = merge(a, b)
    assert merged["goldLedger"] == [first, second]
    assert merge(save(**merged), a, b)["goldLedger"] == [first, second]
    no_balance = {"t": 100, "c": "repair", "d": -10}
    assert merge(a, save(rows=[no_balance]))["goldLedger"] == [first]
    later = save({"rolledUpGold": {"cutoffTs": 100, "totalOut": 10, "count": 1}}, [second])
    assert merge(a, later)["goldLedger"] == [second]


def test_legacy_top_income_survives_new_smaller_income():
    top = {"deltaCopper": 900, "recordedAt": 50, "category": "mail"}
    old = save(rolledUpGold={"topIncome": top, "totalExpense": -100})
    new = save(rolledUpGold={"topIncome": {"a": 20, "t": 60}})
    result = merge(old, new)["summary"]["rolledUpGold"]
    assert result["topIncome"] == top and result["totalExpense"] == 100


def test_partial_categories_do_not_hide_legacy_archive_totals(tmp_path: Path):
    db, source = tmp_path / "db", tmp_path / "ForeverTale.lua"
    roll = {"beforeTs": 100, "totalIncome": 800, "totalExpense": -200,
            "byCategory": {"quest": {"income": 500}}}
    source.write_text(dump_saved_variables(save(rolledUpGold=roll)), encoding="utf-8")
    for _ in range(2):
        sync_lua_file(source, db)
        report = ChronicleAnalytics(db).get_gold_analytics("A")
        cats = {r["category"]: (r["income_gold"], r["expense_gold"]) for r in report["by_category"]}
        assert report["unverified"] and not report["biggest_expenses"]
        assert cats == {"quest": (0.05, 0), "rollup": (0.03, 0.02)}
