"""Web reader integration tests with isolated saves, databases and demo data."""

from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from azeroth_chronicle import web_app


@pytest.fixture()
def sources(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> list[Path]:
    files: list[Path] = []
    for account in ("PRIVATE-0001", "PRIVATE-0002", "PRIVATE-0003"):
        path = tmp_path / "_forever_" / "WTF" / "Account" / account / "SavedVariables" / "ForeverTale.lua"
        path.parent.mkdir(parents=True)
        path.write_text('ForeverTaleDB = { ["characters"] = {', encoding="utf-8")
        files.append(path)
    files[1].write_text(
        '''ForeverTaleDB = {
            ["schemaVersion"] = 8,
            ["addonVersion"] = "1.7.0",
            ["characters"] = {
                ["Player-Reader"] = {
                    ["meta"] = { ["name"] = "月光", ["realm"] = "本机" },
                    ["summary"] = { ["currentLevel"] = 18 },
                }
            }
        }''',
        encoding="utf-8",
    )
    monkeypatch.setattr(web_app, "discover_saved_variables", lambda: files)
    return files


def test_selected_files_only_and_partial_result(tmp_path: Path, sources: list[Path]) -> None:
    with TestClient(web_app.create_app(tmp_path / "local.db")) as client:
        response = client.get("/api/sync-sources")
        assert str(tmp_path) not in response.text
        assert "PRIVATE" not in response.text
        options = response.json()
        assert len(options) == 3
        assert options[0]["flavor"] == "_forever_"
        assert options[1]["account_hint"] == "…0002"
        assert client.get("/api/characters").json() == []
        ids = [option["id"] for option in options]
        result = client.post("/api/sync-local", json=[ids[0], ids[1], ids[1]]).json()
        assert result["files_found"] == 3
        assert result["characters"] == 1
        assert [item["id"] for item in result["synced"]] == [ids[1]]
        assert [(item["id"], item["reason"]) for item in result["failed"]] == [(ids[0], "invalid")]
        character = client.get("/api/characters").json()[0]
        assert character["source_kind"] == "savedvariables"
        assert character["schema_version"] == 8
        assert character["addon_version"] == "1.7.0"
        assert len(character["source_sha256"]) == 64
        assert client.post("/api/seed-demo").status_code == 409


def test_invalid_selection_never_writes(tmp_path: Path, sources: list[Path]) -> None:
    with TestClient(web_app.create_app(tmp_path / "local.db")) as client:
        stale = [s["id"] for s in client.get("/api/sync-sources").json()]
        sources.pop()
        assert client.post("/api/sync-local", json=stale).status_code == 409
        assert client.post("/api/sync-local", json=[str(sources[1])]).status_code == 409
        assert client.post("/api/sync-local", json=[]).json()["synced"] == []
        assert client.post("/api/sync-local?demo=true").status_code == 409
        assert client.post("/api/sync-local", headers={"Origin": "https://example.com"}).status_code == 403
        assert client.get("/api/characters").json() == []


def test_demo_queries_do_not_seed_local_database(tmp_path: Path, sources: list[Path]) -> None:
    with TestClient(web_app.create_app(tmp_path / "local.db")) as client:
        for path in ("", "static/app.js", "static/styles.css", "static/icons.svg", "static/valley.svg"):
            assert client.get("/" + path).status_code == 200
        assert client.get("/api/characters?demo=true").json()[0]["source_kind"] == "demo"
        assert client.get("/api/characters").json() == []
        assert client.post("/api/sync-local").json()["characters"] == 1
        assert client.get("/api/journey?from_level=10&to_level=3").status_code == 422
        for path in ("overview", "journey", "zones", "flights", "gold", "nemesis", "legacy",
                     "milestones", "stamps-pets", "pvp", "travel-report", "export-excel"):
            response = client.get(f"/api/{path}?demo=true&character=Player-Forever-0001")
            assert response.status_code == 200
            assert client.get(f"/api/{path}?character=Player-Forever-0001").status_code == 404
        assert client.get("/api/overview").json()["character"]["name"] == "月光"
        assert client.get("/api/overview?demo=true").json()["character"]["name"] == "艾尔文之光"
        assert client.get("/api/health").json()["characters"] == 1
