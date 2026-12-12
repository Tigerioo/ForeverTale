"""Local FastAPI Web Companion server for ForeverTale (Azeroth Chronicle)."""

from __future__ import annotations

import argparse
import hashlib
import os
import sqlite3
from contextlib import asynccontextmanager
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Lock
from typing import Any

import uvicorn
from fastapi import Body, Depends, FastAPI, HTTPException, Query, Request
from fastapi.responses import FileResponse, Response
from fastapi.staticfiles import StaticFiles

from . import __version__
from .analytics import ChronicleAnalytics
from .db import DEFAULT_DB_PATH
from .excel_export import content_disposition_filename, export_character_excel_bytes
from .lua_parser import LuaParseError
from .sync import discover_saved_variables, seed_demo_data, sync_lua_file

STATIC_DIR = Path(__file__).resolve().parent / "static"
if not STATIC_DIR.is_dir():  # Source checkout, before packaging.
    STATIC_DIR = STATIC_DIR.parent.parent / "static"


def _sources() -> dict[str, Path]:
    # Opaque selections must resolve to a file discovered on this request.
    return {hashlib.sha256(os.fsencode(path)).hexdigest(): path for path in discover_saved_variables()}


def _local_write(request: Request, demo: bool = False) -> None:
    origin = request.headers.get("origin")
    if origin and origin != f"{request.url.scheme}://{request.url.netloc}":
        raise HTTPException(403, "Cross-origin writes are disabled.")
    if demo:
        raise HTTPException(409, "The sample is read-only.")


def create_app(db_path: Path | str | None = None) -> FastAPI:
    resolved_db = Path(
        db_path
        or os.environ.get("FOREVERTALE_DB")
        or os.environ.get("AZEROTH_CHRONICLE_DB")
        or str(DEFAULT_DB_PATH)
    )
    local = ChronicleAnalytics(resolved_db)
    demo_dir: TemporaryDirectory | None = None
    demo_reader: ChronicleAnalytics | None = None
    lock = Lock()

    @asynccontextmanager
    async def lifespan(_: FastAPI):
        nonlocal demo_dir, demo_reader
        try:
            yield
        finally:
            if demo_dir:
                demo_dir.cleanup()
                demo_dir = demo_reader = None

    app = FastAPI(title="ForeverTale", version=__version__, lifespan=lifespan)

    def records(demo: bool = False) -> ChronicleAnalytics:
        # The sample is per-request opt-in. Never change the reader for other tabs.
        nonlocal demo_dir, demo_reader
        if not demo:
            return local
        with lock:
            if demo_reader is None:
                demo_dir = TemporaryDirectory(prefix="forevertale-demo-")
                path = Path(demo_dir.name) / "sample.db"
                seed_demo_data(path)
                demo_reader = ChronicleAnalytics(path)
            return demo_reader

    def _guid(analytics: ChronicleAnalytics, character: str | None) -> str:
        g = analytics.resolve_char_guid(character)
        if not g:
            raise HTTPException(
                status_code=404,
                detail=(
                    "Character not found or ambiguous. Specify a GUID."
                    if character else "No characters found in local SQLite DB. Sync SavedVariables first."
                ),
            )
        return g

    @app.get("/api/health")
    def health() -> dict[str, Any]:
        return {"status": "ok", "db_path": str(resolved_db), "characters": len(local.list_characters())}

    @app.get("/api/characters")
    def api_characters(analytics: ChronicleAnalytics = Depends(records)) -> list[dict[str, Any]]:
        return analytics.list_characters()

    @app.get("/api/overview")
    def api_overview(
        character: str | None = None, analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_character_overview(_guid(analytics, character))

    @app.get("/api/journey")
    def api_journey(
        character: str | None = None,
        from_level: int = Query(1, ge=1, le=100),
        to_level: int = Query(60, ge=1, le=100),
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        if from_level > to_level:
            raise HTTPException(422, "from_level must not exceed to_level.")
        return analytics.get_level_journey(_guid(analytics, character), from_level, to_level)

    @app.get("/api/zones")
    def api_zones(
        character: str | None = None, zone: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_zone_footprint(_guid(analytics, character), zone)

    @app.get("/api/nemesis")
    def api_nemesis(
        character: str | None = None, top_n: int = Query(10, ge=1, le=50),
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_nemesis_and_kills(_guid(analytics, character), top_n)

    @app.get("/api/gold")
    def api_gold(
        character: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_gold_analytics(_guid(analytics, character))

    @app.get("/api/flights")
    def api_flights(
        character: str | None = None, top_n: int = Query(10, ge=1, le=50),
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_flight_analytics(_guid(analytics, character), top_n)

    @app.get("/api/legacy")
    def api_legacy(
        character: str | None = None,
        category: str | None = None,
        only_near_complete: bool = False,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        guid = _guid(analytics, character) if character else None
        return analytics.get_legacy_progress(
            char_guid=guid, category=category, only_near_complete=only_near_complete
        )

    @app.get("/api/milestones")
    def api_milestones(
        character: str | None = None,
        milestone_type: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> list[dict[str, Any]]:
        return analytics.get_milestones(_guid(analytics, character), milestone_type=milestone_type)

    @app.get("/api/pvp")
    def api_pvp(
        character: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_pvp_analytics(_guid(analytics, character))

    @app.get("/api/stamps-pets")
    def api_stamps_pets(
        character: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.get_pets_and_stamps(_guid(analytics, character))

    @app.get("/api/travel-report")
    def api_travel_report(
        character: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> dict[str, Any]:
        return analytics.build_travel_journal_markdown(_guid(analytics, character))

    @app.get("/api/export-excel")
    def api_export_excel(
        character: str | None = None,
        analytics: ChronicleAnalytics = Depends(records),
    ) -> Response:
        filename, payload = export_character_excel_bytes(analytics.db_path, _guid(analytics, character))
        return Response(
            content=payload,
            media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            headers={"Content-Disposition": content_disposition_filename(filename)},
        )

    @app.get("/api/sync-sources")
    def api_sync_sources() -> list[dict[str, str]]:
        options = []
        for identifier, path in _sources().items():
            # Avoid exposing account names and absolute paths.
            standard = len(path.parents) > 4 and path.parent.name == "SavedVariables"
            account = path.parents[1].name if standard else ""
            flavor = path.parents[4].name if standard else ""
            options.append({
                "id": identifier, "file": path.name,
                "account_hint": "…" + account[-4:] if len(account) > 4 else "",
                "flavor": flavor if flavor.startswith("_") and flavor.endswith("_") else "",
            })
        return options

    @app.post("/api/sync-local", dependencies=[Depends(_local_write)])
    def api_sync_local(source_ids: list[str] | None = Body(default=None)) -> dict[str, Any]:
        sources = _sources()
        selected = set(sources) if source_ids is None else set(source_ids)
        if not selected.issubset(sources):
            raise HTTPException(409, "Source list has changed. Review your selection.")
        synced: list[dict[str, Any]] = []
        failed: list[dict[str, Any]] = []
        for identifier, path in sources.items():
            if identifier not in selected:
                continue
            entry = {"file": path.name, "id": identifier}
            try:
                result = sync_lua_file(path, resolved_db)
            except (LuaParseError, UnicodeError, TypeError, OverflowError, RecursionError, AttributeError, LookupError):
                failed.append({**entry, "reason": "invalid"})
            except ValueError:
                failed.append({**entry, "reason": "invalid_or_stale"})
            except OSError:
                failed.append({**entry, "reason": "unreadable"})
            except sqlite3.Error:
                failed.append({**entry, "reason": "database"})
            else:
                if result:
                    synced.append({**entry, "characters": len(result)})
                else:
                    failed.append({**entry, "reason": "empty"})
        return {
            "files_found": len(sources), "synced": synced, "failed": failed,
            "characters": len(local.list_characters()),
        }

    @app.post("/api/seed-demo", dependencies=[Depends(_local_write)])
    def api_seed_demo() -> dict[str, Any]:
        # Compatibility for explicit CLI/tests. The web reader only uses ?demo=true.
        with lock:
            if local.list_characters():
                raise HTTPException(409, "Demo seeding requires an empty database.")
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
