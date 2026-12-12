"""Observed cash balances, independent of income, spending and transaction totals."""

from __future__ import annotations

import re
from typing import Any, Iterator, NamedTuple

from .career_stats import parse_count
from .saved_variables import MAX_UNIX_SECONDS


class Balance(NamedTuple):
    copper: int
    level: int = 0
    at: int = 0

    def rank(self) -> tuple:
        # Keep dates and levels attached to one observation. Unknown metadata
        # never beats a dated observation of the same amount.
        return self.copper, bool(self.at), -self.at, bool(self.level), -self.level


_COIN = re.compile(r"([0-9][0-9, ]{0,30})\s*\|T[^|]*?(Gold|Silver|Copper)Icon(?::[^|]*)?\|t\s*")
_UNITS = {"Gold": 10000, "Silver": 100, "Copper": 1}


def parse_money(value: Any) -> int | None:
    """Stat 334 is raw copper or an exact sequence of amounts and coin textures."""
    if not isinstance(value, str) or "|T" not in value:
        return parse_count(value)
    text = re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", value).strip()
    text = text.replace("，", ",").replace("\xa0", " ").replace("\u202f", " ")
    total = pos = 0
    while pos < len(text):
        match = _COIN.match(text, pos)
        if not match:
            return None
        amount = parse_count(match[1])
        if amount is None:
            return None
        total += amount * _UNITS[match[2]]
        pos = match.end()
    return parse_count(total)


def _entries(value: Any):
    if isinstance(value, dict):
        return value.items()
    return enumerate(value, 1) if isinstance(value, list) else ()


def ledger_balance(row: dict) -> int | None:
    for key in ("b", "balanceCopper", "balance"):
        if row.get(key) is not None:
            return parse_count(row[key])
    return None


def rollup(char: dict) -> dict:
    """The current client writes the summary; legacy saves used a character field."""
    return (char.get("summary") or {}).get("rolledUpGold") or char.get("rolledUpGold") or {}


def rollup_count(roll: dict) -> int:
    explicit = parse_count(roll.get("count", roll.get("rowsRolled")))
    if explicit is not None:
        return explicit
    categories = roll.get("byCat") or roll.get("byCategory") or {}
    if not isinstance(categories, dict):
        return 0
    return sum(parse_count(r.get("cnt", r.get("count"))) or 0
               for r in categories.values() if isinstance(r, dict))


def _observations(char: dict):
    summary = char.get("summary") or {}
    yield summary.get("highestGoldSeen"), summary.get("highestGoldLevel"), summary.get("highestGoldAt")
    yield summary.get("peakMoneyCopper"), None, None
    # moneyVerifiedAt may be a login refresh, not the first time this
    # amount was reached. The current level cannot date an older peak.
    yield summary.get("lastMoney"), None, None
    for _, row in _entries(char.get("goldLedger")):
        if isinstance(row, dict):
            yield ledger_balance(row), row.get("level", row.get("l")), row.get("recordedAt") or row.get("ts") or row.get("t")
    for level, snap in _entries(char.get("levelSnapshots")):
        if isinstance(snap, dict) and snap.get("source") == "live":
            yield snap.get("goldCopper"), snap.get("level", level), snap.get("ts")
    for data in (summary, char):
        roll = data.get("rolledUpGold") or {}
        for level, value in _entries(roll.get("byLevel")):
            # Numeric byLevel entries in v8 are the last actual balance.
            # Other versions store dictionaries of income/expenses here.
            if type(value) in (int, float):
                yield value, level, None

    profile = char.get("serverProfile") or {}
    for key, raw in _entries(profile.get("statMap")):
        if str(key) == "334":
            yield parse_money(raw), None, None
            return
    for _, row in _entries(profile.get("statistics")):
        if isinstance(row, dict) and str(row.get("id")) == "334":
            yield parse_money(row.get("value")), None, None


def observations(char: dict) -> Iterator[Balance]:
    for amount, level, at in _observations(char):
        copper = parse_count(amount)
        if copper is None:
            continue
        lv = parse_count(level) or 0
        ts = parse_count(at) or 0
        yield Balance(copper, lv if lv <= 255 else 0, ts if ts <= MAX_UNIX_SECONDS else 0)
