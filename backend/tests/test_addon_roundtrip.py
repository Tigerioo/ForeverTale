"""Use actual compact addon rows instead of a hand-maintained sample schema."""

import shutil
import subprocess
from pathlib import Path

import pytest

from azeroth_chronicle.analytics import ChronicleAnalytics
from azeroth_chronicle.sync import sync_lua_file

ROOT = Path(__file__).resolve().parents[2]
LUA = shutil.which("lua5.1") or shutil.which("luajit")
# Serialize only real table fields. In the client, computed metatable aliases
# disappear when the game writes SavedVariables to disk.
SAVE_SCRIPT = r"""
dofile("tests/lua/tracker.lua")
local function serialize(value)
    if type(value) == "string" then return string.format("%q", value) end
    if type(value) ~= "table" then return tostring(value) end
    local rows = {}
    for k, v in pairs(value) do
        rows[#rows + 1] = "[" .. serialize(k) .. "]=" .. serialize(v)
    end
    return "{" .. table.concat(rows, ",") .. "}"
end
local file = assert(io.open(arg[1], "w"))
file:write("ForeverTaleDB = " .. serialize(ForeverTaleDB))
file:close()
"""


@pytest.mark.skipif(not LUA, reason="requires Lua 5.1 or LuaJIT")
def test_compacted_addon_replay_imports_without_drift(tmp_path: Path) -> None:
    script, save = tmp_path / "replay.lua", tmp_path / "ForeverTale.lua"
    script.write_text(SAVE_SCRIPT, encoding="utf-8")
    subprocess.run([LUA, str(script), str(save)], cwd=ROOT, check=True)
    db = tmp_path / "reader.db"
    reader = ChronicleAnalytics(db)
    for _ in range(2):
        sync_lua_file(save, db)
        overview = reader.get_character_overview("Player-A")
        assert overview["kpis"]["quest_count"] == 2
        assert overview["kpi_sources"]["quest_count"]["detail"] == 1
        zones = reader.get_zone_footprint("Player-A")["zones"]
        assert {z["zone_name"]: z["seconds"] for z in zones} == {"Forest": 7, "Lake": 69}
        rows = reader.get_gold_analytics("Player-A")["by_category"]
        assert sum(round(r["income_gold"] * 10000) for r in rows) == 58
        assert sum(round(r["expense_gold"] * 10000) for r in rows) == 558
        assert sum(r["tx_count"] for r in rows) == 5
        assert sorted(m["title"] for m in reader.get_milestones("Player-A")) == ["a", "b"]
