"""Local FastAPI Web Companion server for ForeverTale (Azeroth Chronicle)."""

from __future__ import annotations

import argparse
import os
from pathlib import Path
from typing import Any

import uvicorn
from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import FileResponse, Response
from fastapi.staticfiles import StaticFiles

from .analytics import ChronicleAnalytics
from .db import DEFAULT_DB_PATH
from .excel_export import content_disposition_filename, export_character_excel_bytes
from .sync import discover_saved_variables, seed_demo_data, sync_lua_file

STATIC_DIR = Path(__file__).resolve().parent.parent / "static"


def create_app(db_path: Path | str | None = None) -> FastAPI:
    resolved_db = Path(
        db_path
        or os.environ.get("FOREVERTALE_DB")
        or os.environ.get("AZEROTH_CHRONICLE_DB")
        or str(DEFAULT_DB_PATH)
    )
    analytics = ChronicleAnalytics(resolved_db)

    app = FastAPI(title="ForeverTale", version="0.8.0")

    def _guid(character: str | None) -> str:
        g = analytics.resolve_char_guid(character)
        if not g:
            raise HTTPException(
                status_code=404,
                detail="No characters found in local SQLite DB. Sync SavedVariables or seed demo data first.",
            )
        return g

    @app.get("/api/health")
    def health() -> dict[str, Any]:
        return {"status": "ok", "db_path": str(resolved_db), "characters": len(analytics.list_characters())}

    @app.get("/api/characters")
    def api_characters() -> list[dict[str, Any]]:
        return analytics.list_characters()

    @app.get("/api/overview")
    def api_overview(character: str | None = None) -> dict[str, Any]:
        return analytics.get_character_overview(_guid(character))

    @app.get("/api/journey")
    def api_journey(
        character: str | None = None,
        from_level: int = Query(1, ge=1, le=100),
        to_level: int = Query(60, ge=1, le=100),
    ) -> dict[str, Any]:
        return analytics.get_level_journey(_guid(character), from_level, to_level)

    @app.get("/api/zones")
    def api_zones(character: str | None = None, zone: str | None = None) -> dict[str, Any]:
        return analytics.get_zone_footprint(_guid(character), zone)

    @app.get("/api/nemesis")
    def api_nemesis(character: str | None = None, top_n: int = Query(10, ge=1, le=50)) -> dict[str, Any]:
        return analytics.get_nemesis_and_kills(_guid(character), top_n)

    @app.get("/api/gold")
    def api_gold(character: str | None = None) -> dict[str, Any]:
        return analytics.get_gold_analytics(_guid(character))

    @app.get("/api/flights")
    def api_flights(character: str | None = None, top_n: int = Query(10, ge=1, le=50)) -> dict[str, Any]:
        return analytics.get_flight_analytics(_guid(character), top_n)

    @app.get("/api/legacy")
    def api_legacy(
        character: str | None = None,
        category: str | None = None,
        only_near_complete: bool = False,
    ) -> dict[str, Any]:
        guid = analytics.resolve_char_guid(character) if character else None
        return analytics.get_legacy_progress(
            char_guid=guid, category=category, only_near_complete=only_near_complete
        )

    @app.get("/api/milestones")
    def api_milestones(
        character: str | None = None,
        milestone_type: str | None = None,
    ) -> list[dict[str, Any]]:
        return analytics.get_milestones(_guid(character), milestone_type=milestone_type)

    @app.get("/api/travel-report")
    def api_travel_report(character: str | None = None) -> dict[str, Any]:
        return analytics.build_travel_journal_markdown(_guid(character))

    @app.get("/api/export-excel")
    def api_export_excel(character: str | None = None) -> Response:
        filename, payload = export_character_excel_bytes(resolved_db, _guid(character))
        return Response(
            content=payload,
            media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            headers={"Content-Disposition": content_disposition_filename(filename)},
        )

    @app.post("/api/sync-local")
    def api_sync_local() -> dict[str, Any]:
        files = discover_saved_variables()
        synced: list[dict[str, Any]] = []
        for p in files:
            res = sync_lua_file(p, resolved_db)
            synced.append({"file": p.name, "characters": len(res)})
        return {"files_found": len(files), "synced": synced, "characters": len(analytics.list_characters())}

    @app.post("/api/seed-demo")
    def api_seed_demo() -> dict[str, Any]:
        counts = seed_demo_data(resolved_db)
        return {"seeded": True, "counts": counts}

    if STATIC_DIR.exists():
        app.mount("/static", StaticFiles(directory=str(STATIC_DIR)), name="static")

    @app.get("/")
    def index() -> FileResponse:
        return FileResponse(STATIC_DIR / "index.html")

    return app


def main() -> None:
    parser = argparse.ArgumentParser(description="Run ForeverTale Local Web Companion")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB_PATH)
    parser.add_argument("--seed-demo-if-empty", action="store_true", help="Auto-seed demo data if DB has no characters")
    args = parser.parse_args()

    analytics = ChronicleAnalytics(args.db)
    if args.seed_demo_if_empty and not analytics.list_characters():
        seed_demo_data(args.db)
        print(f"[ForeverTale] Empty DB detected — seeded demo Lv.1-60 journey into {args.db}")

    print(f"[ForeverTale] Web Companion running at http://{args.host}:{args.port}")
    uvicorn.run(create_app(args.db), host=args.host, port=args.port, log_level="info")


if __name__ == "__main__":
    main()
