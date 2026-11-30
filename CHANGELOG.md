# Changelog

All notable changes to **ForeverTale (无限物语)** will be documented in this file.

## [1.0.0] - 2026-12-01

### Added
- **Full Internationalization (English `enUS` & Simplified Chinese `zhCN` / `zhTW`)**:
  - Automatically detects your WoW client locale via `GetLocale()`.
  - Live language switcher via `/ft lang [auto|zh|en]` or the Settings panel (`ESC -> Options -> AddOns -> ForeverTale`).
  - Added English Classic Azeroth zone alias table (`EN_ZONE_ALIAS`) for full zone-proximity & exploration radar support on `enUS`/`enGB` clients.
- **Battle.net Server-Side Career Profile (`Profile.lua` & `Career` / `生涯档案` tab)**:
  - Passively reads 6 server-persisted data sources: lifetime completed quests, Mounts / Battle Pets / Toys collections, full Azeroth faction reputations, primary & secondary professions with cached recipe counts, PvP lifetime honorable kills & Classic rank, and native Blizzard statistics (when exposed by client).
  - Added `Collections` (`坐骑与藏品`) sub-tab inside `Armory` (`兵器谱`) and dedicated `Career` (`生涯档案`) chapter.
- **Standard Release Infrastructure**:
  - Added MIT `LICENSE`, BigWigsMods `.pkgmeta`, GitHub Actions auto-packager workflow, and CurseForge/Wago compliant `.toc` headers.

### Improved
- **Persistent Level Stats on Companion HUD**: HUD line 3 now displays persisted level-wide quest, kill, and gold totals across `/reload`, while the tooltip shows both Level Stats and This Session stats.
- **Unified Branding & Polish**: Renamed sidebar tab to `Overview` (`总览`) and removed all legacy naming and developer phrasing from player-facing UI.
- **Multi-PC Sync & Excel Export**: Extended CRDT lossless merger (`forevertale-sync`) and 12-sheet styled Excel workbook exporter (`forevertale-excel`) to include `serverProfile` reputations, professions, PvP, and collections.

## [0.9.0] - 2026-11-30

### Added
- **Armory & Gear Chronicle (`Armory.lua`)**: Live `C_TransmogCollection` weapon & armor appearance tracker, passive gear longevity ("Heirlooms") tracker (worn duration, level span, kills accompanied), and Lv.1–60 gear evolution timeline.
- **Wilderness-Only Deduplicated Footprints**: Automatically excludes capital cities and merges indoor subzones into their canonical parent zone.
- **Multi-PC CRDT Lossless Merger & Multi-Sheet Excel Export**: Added local private-Git multi-PC lossless sync and styled `.xlsx` workbook export.

## [0.8.0] - 2026-11-29

### Changed
- Rebranded to **ForeverTale (无限物语 · 艾泽拉斯旅行日志)** with `/ft` primary slash command (keeping `/ac` compatibility) and seamless SavedVariables migration.
- Redesigned UI around personal travel journaling (`Overview`, `Zones & Flights`, `Nemesis & Allies`, `Gold Ledger`, `Heritage`, `Roster`) and upgraded the museum-grade **Travel Postcard** with one-click Clean Screenshot mode.
