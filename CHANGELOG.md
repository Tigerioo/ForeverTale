# Changelog

All notable changes to **ForeverTale** will be documented in this file.

## [1.7.2] - 2026-12-12

### 更新亮点

- `/ft gold` 现在按角色核对官方最大金币数量和已记录的随身余额。峰值等级和时间只取自对应记录，余额曲线保留实际最高点和最低点。
- 收支合计和最大流水分开展示。可切换「仅明细」与「含归档」，旧档可能重叠时默认仅统计保留明细。近七天余额不连续时暂停坐骑预算预测。
- 修复本地阅读器导入旧装备日期失败和跨设备同步重复计入已合并金币的情况。
- 根据前后余额识别重复扣款，保留同秒真实交易。旧版归档保留大额收支，分类缺失的差额单独标明。同步前另存内容不同的游戏备份。
- 去除重复的野外阵亡明细，补查旧版死亡回顾。残缺的等级快照按部位补充有历史依据的推算，保留实拍和明确空置的部位。
- 点击印章提醒可直接查看对应角色的印章。错过提醒时，打开印章簿的「最近获得」即可回看。

### Release notes

- The treasury checks the official maximum against observed balances. Peak dates and levels come from matching records. The curve preserves its highs and lows.
- Separate ledger totals from the largest recorded entries. Switch between retained details and totals including archives. Suspect archives are excluded by default in the journal. Mount estimates require a full week of continuous balances.
- Fixed companion imports with invalid legacy item dates and reconciled combined receipts with matching detailed transactions during sync.
- Check balances to distinguish duplicates from separate payments within one second. Preserve large legacy transactions, label uncategorized archive amounts and retain distinct game backups before sync.
- Filter duplicate deaths and check the legacy death recap when needed. Fill gaps in partial gear snapshots from historical evidence while preserving confirmed items and empty slots.
- Click a seal notification to open the matching character and seal. The new Recent seals filter lists recent gains even when multiple seals unlock together.

## [1.7.1] - 2026-12-12

### 更新亮点

- **等级装备快照**。输入 `/ft snap` 查看各等级的装备。登录、升级和换装时检查 19 个栏位，保留该级最后一次可靠的整套记录。历史推算会标明来源，未知部位显示问号。
- **野外 PvP**。输入 `/ft pvp` 在击杀和阵亡记录之间切换。可从死亡回顾识别对手，手动确认、修改或撤销未识别的阵亡关联。总次数无法还原旧对手的姓名。
- **数据来源**。输入 `/ft sources` 查看官方统计、本地累计及读取时间。修复短途停留、升级、任务与收支统计的漏记和重复计数。
- **显示与隐私**。新增三套配色、缩放、减少动效、勿扰模式、冒险建议选项、公会分享预览和手账卡片隐私控制。
- **本地伴侣**。改进阅读器、导出、存档校验和多设备同步，保留装备栏位、阵亡修订与随笔编辑记录。

### Release notes

- Fixed the equipment mirror to show the last known outfit per level, including levels without a swap. Rebuilt older outfits from observed wear ranges and change events. Estimates, known empty slots and gaps are now distinct. Incomplete reads no longer replace a reliable outfit.
- World PvP now shows deaths outside instances alongside a separate kill log. Death recap evidence links hostile players to losses. Unidentified entries can be confirmed, corrected or undone without double counting.
- Added a per-character data source panel and aligned lifetime counters in the journal, web reader and exports. A valid server zero remains visible. Failed reads preserve prior observations and their original dates.
- Fixed missing time on short visits and level transitions, delayed played-time replies, duplicate quest events, false expenses after failed balance reads, and lost income when purchases follow sales.
- Added three journal palettes, automatic screen fitting, adjustable scale, reduced motion, quiet mode and a choice of adventure suggestions. Guild announcements default to off on new installs.
- Restored the timeline link, added pagination, and retained note edits, pins and deletions across compaction and device merges. Added postcard privacy, guild share previews and a confirmation step for manual pruning.
- Added source checks, rollback on invalid imports, safer multi-device writes and a local reader with selectable files, isolated demo data, reading preferences and export controls.
- Added Lua 5.1 event and journal tests, strict link and translation checks, SQLite regression tests and a Chromium reader test.

## [1.7.0] - 2026-12-09

### Added
- **Micro-Kernel & 4-Module On-Demand Architecture (`ForeverTale_UI`, `ForeverTale_LocaleEN`, `Core/UILoader.lua`)**:
  - Split the main UI shell & all domain views into a true `LoadOnDemand` sub-addon (`ForeverTale_UI`, `0 KB` main-window RAM until first `/ft` open) and moved all 4,200+ English locale keys into an on-demand `ForeverTale_LocaleEN` pack (`0 KB` on Chinese clients), forming a lean 4-module release bundle.
  - Added dirty-epoch caching (`<1 KB` tab switching), compact **Schema v8** SavedVariables rollups, a coroutine login pipeline, incremental domain-owned Wax-Seal evaluation, and `-90.6%` TGA media compression.
- **Zero-Backdrop GPU Material Engine & Unified Obsidian Gold Aesthetic (`Core/Surface.lua`, `Core/Motion.lua`, `Core/Theme.lua`)**:
  - Replaced legacy backdrops with a lightweight GPU material & gradient surface layer featuring circular masks, 3D studio lighting, and unified Obsidian Gold styling across all 10 chapters.
- **Companion UX Suite — Global Quick-Search, NextAction Brain & WorldMap Fog Pins (`UI/QuickSearch.lua`, `Systems/NextAction.lua`, `Systems/Navigator.lua`)**:
  - Added Spotlight-style **Global Quick-Search (`/ft find` / `Ctrl+K`)** indexing zones, 549 DB2 exploration sub-zones, 34 dungeons/raids, 65+ Heritage achievements, 66 Wax Seals, quest chains, Hunter Pets, companions, and PvP rivals in `<1ms`.
  - Added context-aware **NextAction** recommendations (near-complete zone exploration, level-fit un-cleared dungeons, ≥85% Heritage/Wax-Seal sprints, mount gold readiness, and **Warband Alt Rested XP Cap alerts** when an alt reaches `>= 140%` offline rested XP), plus combat-safe ESC stacking and WorldMap unexplored fog pins.
- **Atlas 2.0 3-Zone Interactive Layout, Dungeon World Atlas (`/ft dmap`), 5-Tab Settings Console & Warband Quick-Switch Strip (`UI/Views/AtlasView.lua`, `UI/Views/DungeonAtlasView.lua`, `UI/Settings.lua`, `UI/Views/HeroCodexView.lua`)**:
  - Streamlined Atlas 2.0 into a clean 3-zone drill-down layout with zero-black-box rendering, fixed overlapping labels, blank zone dossiers, and missing `zhCN` glyphs.
  - Added a dedicated **Dungeon World Atlas (`副本 -> 副本分布图` / `/ft dmap`)** plotting all 34 Classic & WoW Forever dungeons/raids on Blizzard's native Azeroth World / Eastern Kingdoms / Kalimdor map tiles with zoom/pan, smart Cluster Hubs (Blackrock Mountain 5x, Scarlet Monastery 2x, Azshara Timbermaw 2x) that fan out on zoom, run-count badges (hidden for 0-run dungeons; gold level-fit highlight), per-character default with 1-click Warband Total toggle, persistent `dungeonStats` run/time tracking, weekly Raid Lockout status, Top Companions, and 1-click 3D Road Navigation.
  - Redesigned AddOn Settings into a categorized **5-Tab Card Console**, and added a full-width **Warband Character Quick-Switch Card Strip** with offline alt pedestal on the Overview cover.
- **Interactive Class-Color Donut Pie Charts for World PvP & 1v1 Duels (`UI/Widgets/Charts.lua`, `UI/Views/PvPView.lua`, `Systems/PvP.lua`)**:
  - Added an anti-aliased multi-slice Donut Pie Chart widget (`Charts.CreateDonutChart`) powering **World PvP Slain Class Distribution** (with victim class/name resolution & HK feed deduplication) and **1v1 Duel Opponent Class Mix** (toggleable `Win Rates / Class Pie` switcher).
- **Backend Companion v1.7 Alignment, CI & Modular AddOn Refactors (`backend/`, `.github/workflows/ci.yml`, `scripts/lint_addon.py`)**:
  - Fixed `backend/pyproject.toml` packaging (`backend/README.md`), extended lossless multi-PC CRDT merging to cover `pvpData`, `hunterPets`, `flightDurations`, `hunterPetDiscoveries`, and `instanceEntries`, synced 5 new SQLite tables (`pvp_kills`, `pvp_matches`, `pvp_duels`, `hunter_pets`, `stamp_progress`), added `/api/pvp` & `/api/stamps-pets`, Web Dashboard PvP Donut view, Excel `PvP战绩` / `猎人宠物` sheets, and new MCP tools (`get_pvp_analytics`, `get_pets_and_stamps`).
  - Split oversized Lua modules cleanly into `Systems/StampsCatalog.lua` and `UI/Views/ClassicProfileView.lua`, and added automated GitHub Actions CI (`lua5.1` bytecode + TOC/locale validator + `pytest`).

### Fixed
- Prevented hover glow alpha animation from washing out hovered equipment slots to solid white (`Core/Motion.lua`).
- Removed `UI-ActionButton-Border` icon smudge on paperdoll slots and fixed `OutfitStudioView` hover tooltip crash.

## [1.6.2] - 2026-12-08

### Added
- **Built-In Dual-Continent Road Graph, A* Solver & Zero-Taint Route Lines (`Systems/RoadGraph.lua`, `Systems/Navigator.lua`)**:
  - Added an original, lightweight **295-node / 656-edge** Eastern Kingdoms & Kalimdor road topology (`58 KB`, MIT) connecting all Classic zones exclusively through real roads, bridges, tunnels, mountain passes, and lifts (Thandol Span, Dun Algaz, Thoradin's Wall, The Bulwark, Blackrock Mountain, Great Lift, Talondeep Path, Timbermaw Hold).
  - Added **zero-taint read-only route line overlays** on both **WorldMap (`WorldMapFrame:GetCanvas()`)** and **Minimap (`Minimap`)** — never calls `AddDataProvider` or `AcquirePin`, draws dark-outlined gold/teal solid road lines + dashed off-road approach legs + walked-segment fade + destination marker, supports zoom scaling, Liang-Barsky edge clipping, rotating minimap (`rotateMinimap`), and round/square minimap clipping, with **0% idle `OnUpdate`** when cleared.
  - Upgraded `ForeverTaleNavArrow` to **turn-by-turn road steering** (pointing to the next road junction with turn + total road distance, automatic junction advance, and throttled off-route rerouting).
- **Optional Public API Bridge for Polestar & Shortest Path Forever (`Systems/Navigator.lua`, `UI/Settings.lua`, `Tools/Commands.lua`)**:
  - Auto-detects installed `Polestar` (`Polestar.Nav.API` v1) or `Shortest Path Forever` (`ShortestPathForever.API` v1/v2) and cleanly hands off waypoints via their documented public APIs while hiding ForeverTale's own arrow & route lines to prevent overlap (zero code/data sharing; combat-lockdown safe with deferred post-combat cancellation).
  - Added Settings toggles (`navRouteLines`, `navExternalBridge`) and `/ft nav [lines|bridge|status|clear]` slash commands for instant switching.

### Fixed
- **CRITICAL — 100% Blizzard `1.60.1.70450` DB2 Exploration Coordinate Overhaul (`Systems/Navigator.lua`, `Systems/AtlasData.lua`)**:
  - Replaced all legacy hand-typed `EXPLORE_LANDMARKS` entries (which had **74 severe coordinate errors** up to 73 units off and **206 missing/mismatched subzones**, including Duskwood's Twilight Grove `黎明森林`, Brightwood Grove `阳光树林`, Tranquil Gardens Cemetery `静谧花园墓场`, Manor Mistmantle `密斯特曼托庄园`, Wetlands' Raptors Ridge `恐龙岭`, Elwynn's Stone Cairn Lake `石碑湖`, and Alterac's Uplands `山头营地`) with **100% client-verified Blizzard `1.60.1.70450` DB2 data** across all **43 exploration zones / 549 official sub-zones** (including WoW Forever's new zones `河林 [2548]`, `海加尔山 [2482]`, and `辛德拉 [2652]`) with O(1) **ZH + EN** exact lookup.
  - Added official WoW Forever `1.60.1` `uiMapID` mappings (`2482`, `2521`, `2548`, `2652`) to `AtlasData.CLASSIC_ZONE_MAP_IDS`.
- **Eastern Plaguelands `1.60.1` Expanded Canvas Re-Projection (`Systems/Navigator.lua`, `Systems/RoadGraph.lua`, `Systems/GuideData.lua`, `ForeverTale_Pets/HunterPetsData.lua`)**:
  - Re-projected all Eastern Plaguelands `[1423]` coordinates from Classic Era `1.15.9` to WoW Forever `1.60.1`'s expanded New Avalon map bounds across all 22 exploration sub-zones, 11 road nodes, Stratholme, Light's Hope Chapel, Naxxramas, Balance of Light and Shadow, and Plagued Swine hunter pet coords.

## [1.6.1] - 2026-12-08

### Added
- **Hunter-Only On-Demand Pet Codex (`ForeverTale_Pets`, `LoadOnDemand: 1`, `/ft pet`)**:
  - Packaged as a true `LoadOnDemand` companion sub-addon inside the same release zip — **0 KB memory & zero load on non-Hunter characters**, automatically loaded on Hunter login and adding a dedicated **Pets (`宠物`)** primary sidebar chapter with 4 sub-views (`我的兽栏` / `稀有图鉴` / `技能抓捕` / `家族百科`).
  - **Petopia-Verified Knowledge Base**: All **17 Classic pet families** (damage/armor/health modifiers, diets, teachable skills), **49 iconic & rare beasts** (Broken Tooth, Humar, Ghost Saber, Lupos, Mazzranache, King Bangalash, etc.) with live 3D `PlayerModel` preview, wishlist, collected check, and 1-click **3D Compass Navigation**, plus **13 Beast Training skills (57 trainable ranks)** with dual-engine live sync (`GetCraftInfo` / `IsSpellKnown`).
  - **Zero-Taint Wild Beast Tooltip (`/ft pet tooltip`)**: Hovering any of **297 Classic wild beast NPCs** highlights unlearned pet skill ranks, notable rare codex status, and automatically catalogs newly discovered WoW Forever wild beasts.
  - **Live Pet Companionship Chronicle**: Passively tracks active & stabled pets (happiness, attack speed, companionship hours, kills, boss assists, custom memos) and preserves released pets in a **Retired Memorial (`退役纪念堂`)**.
- **Level-Tiered Dungeon Guide & Current-Level Fit Recommendations (`Systems/GuideData.lua`, `Systems/Profile.lua`, `UI/Views/ClassicViews.lua`)**:
  - Added exact `minLv` / `maxLv` / `isRaid` metadata across all **34 Classic & WoW Forever dungeons/raids** (splitting `血色大厅 Lv.30–40` and `血色修道院 Lv.34–45`), organized chronologically into **5 level tiers** (`Lv.13–32` → `Lv.28–46` → `Lv.41–55` → `Lv.54–60` → `Lv.60 Raids`).
  - Added a clickable **`当前 Lv.XX 适龄`** KPI card and a **`★ 当前适龄`** filter pill so players immediately know which dungeons fit their current level, with dungeon-first cards, Blizzard difficulty-colored level tags, boss + entrance zone labels, and hover tooltips with entrance coordinates & tips.

### Changed
- **Categorized Heritage Achievement Codex (`UI/Views/HeritageView.lua`)**:
  - Replaced the unlabeled 65-circle monochrome matrix and redundant mini boss wall with a **7-tab categorized codex** (`全部传承` + 6 Master Pillars), grouped 2-column named achievement cards (real icon + name + category/progress + progress bar), inline status filters (`All / Active / Done / Locked`) + real-time search, and a full-height right dossier with live Blizzard criteria checklists, embedded strategy guides, and 1-click HUD pin / waypoint buttons.
- **Inline Wax-Seal Progression Dossier (`UI/Views/LifeStampsView.lua`)**:
  - Replaced redundant tavern/wanted tutorial boxes on the right column with a full-height **inline 5-tier progression dossier** (with live compound/meta checklists, secret feat clues, strategy tips, and 1-click Equip/Share buttons), and shortened tile progress readouts to eliminate truncation.
- **Global Full-Width `854×600` Layout & Copy Polish (`ClassicViews.lua`, `HeroCodexView.lua`, `AtlasView.lua`, `ArmoryView.lua`, `WarbandView.lua`, `PvPView.lua`, `TreasuryView.lua`)**:
  - Expanded all 7 classic data views (Dungeon Boss Wall, Level Journey & Flights, Reputation & Professions, Career Life Stats, Wardrobe Codex, Collections, Gold Ledger, and Heritage Catalog) from legacy `682×386` cards to full edge-to-edge `854×600` grids with wider `206px` KPIs and `263px` boss cards.
  - Cleaned up redundant tutorial copy, eliminated text collisions and truncations across ZH & EN (`3,724` EN locale keys at 100% parity).

### Fixed
- **Main Panel & Blizzard Settings Window Layering (`UI/Shell.lua`, `UI/Settings.lua`)**:
  - Lowered `ForeverTaleMainFrame` from `HIGH` to native `MEDIUM` strata with `SetToplevel(true)` so Blizzard's ESC Menu and Settings Panel always render above it.
  - `AC.OpenSettings()` now automatically hides the main panel (and changelog dialog) before opening Blizzard Settings (with a combat-lockdown guard), and clicking "Open Travel Journal" inside Settings cleanly hides Settings and brings ForeverTale back to the front.

## [1.6.0] - 2026-12-06

### Added
- **Adventure Guidance Hub (`/ft guide`) & Floating 360° Compass Arrow (`Systems/GuideData.lua`, `Systems/Navigator.lua`, `Media/NavArrow.tga`)**:
  - **34-Boss Wall**: Added the 4 missing WoW Forever `1.60.1` 5-man dungeons (`挖掘场：湿地`, `沉没之城`, `克罗多克要塞`, `黑喉要塞`) with Delver achievement auto-clear, an `无限新本` filter pill, and 33 Classic + Forever dungeon/raid entrance pins.
  - **All-In-One Guidance Engine**: Live `C_QuestLog.IsQuestFlaggedCompleted` key quest-chain progress, class-filtered leveling gear milestones, `C_TransmogCollection.GetAppearanceSourceDrops` appearance source resolution, 65 Heritage guides with Top-5 recommender, and 66 Wax-Seal strategy tips + 8 Secret Feat clues.
  - **Floating Rotating Compass Arrow & Exploration Chain (`/ft explore`, `/ft clearnav`)**: Pairs Blizzard's native `C_Map.SetUserWaypoint` with a draggable on-screen 360° compass arrow (`NavArrow.tga` + `MinimapArrow` fallback), live yards/ETA, proximity color shifts, auto-arrival, 43-zone landmark coordinates, and an event-driven fog-gap solver (`C_MapExplorationInfo.GetExploredMapTextures`) that advances automatically as you discover subzones.
- **3-Pillar PvP Combat Center (`Systems/PvP.lua`, `UI/Views/PvPView.lua`)**:
  - Dedicated **PvP** chapter organized into **Open World (`野外`)**, **Battlegrounds (`战场`)**, and **1v1 Duels (`插旗`)**.
  - Universal Honor Kill attribution across World & Battlegrounds, live Battleground match archive with win/loss detection and WSG/AB/AV mastery tracking, and 1v1 duel history with a 9-class matchup table and win streaks.
- **Wax-Seal Mastery 2.0 (`66` Seals in `Systems/Stamps.lua`, `UI/Views/LifeStampsView.lua`)**:
  - Expanded to **45 retuned 5-tier classic seals**, **7 multi-dimensional compound trials** (`1.5x` score weight with live AND-logic checklists), **6 Grand Meta-Seals** (`2.5x` score weight dependency trees), and **8 Secret Feats of Strength** (Rank 6 Mythic Crimson-Gold, `+150` bonus score).
- **Dynamic Context HUD, Instance Cap Guard & Standalone Minimap Button (`Systems/LiveScene.lua`, `UI/HUD.lua`)**:
  - Automatically adapts HUD colors and telemetry across **5-Man Dungeons**, **Raids**, **Battlegrounds**, and **Flight Master Taxis** (with plausibility & overtime guards), tracks rolling **5/hr & 30/24h Instance Lockout Windows**, and prints concise exit chat recaps (`/ft hud [on|off|lock|fade|dynamic|summary|demo]`).
  - Added a **standalone draggable Minimap Button** (`/ft minimap [on|off|reset]`, Settings toggle) that remains accessible even when HUD is hidden — supports round & square minimaps, zero idle `OnUpdate`, hover summary with **Warband Total Gold**, left-click main window, Shift+left-click HUD toggle, and right-click quick menu (with Note, Postcard & dynamic Show/Hide HUD).
- **Item Tooltip Gear Chronicle (`Systems/Armory.lua` / `/ft tooltip`)**:
  - Zero-taint `TooltipDataProcessor.AddTooltipPostCall` (with Classic fallback) appends acquisition date/level/zone, source (Boss Drop / Quest / Crafted / Looted), companionship time & kills, bag status, and cross-alt Warband history when hovering gear in bags, paperdoll, or chat links.
- **Warband Total Gold Breakdown & Offline Rested XP Projection (`Core/Analytics.lua`, `UI/Views/TreasuryView.lua`, `UI/Views/WarbandView.lua`)**:
  - Added hoverable per-character gold distribution tooltips (with percentage share & multi-realm labels) on Treasury Vault's Warband Gold card, Warband top summary strip, HUD tooltip, and Minimap button tooltip, plus `Most Gold` / `Most Rested` sorting and multi-alt pagination (`<` / `>`) in Warband.
- **Global Grouped Audio Engine (`Systems/Audio.lua`)**:
  - 4 configurable Blizzard native sound groups (Glory / Radar / Subtle / UI) with cooldowns, combat mute (preserving urgent Rival / Cap / Achievement alerts), SFX-to-Master escalation, and in-Settings preview.

### Changed
- **Smart Days-Based Duration Formatting (`AC.FormatPlayTime`, `AC.FormatDuration`, `AC.FormatShortDuration`)**:
  - All playtime and duration readouts `>= 24h` automatically convert into **Days** (`3天5h` / `3d 5h`, `42.5天` / `42.5d`, `160天` / `160d`) across the entire UI (including sidebar, top bar, HUD, Minimap, Postcard, Atlas, Armory, Warband, daily narrative, guild shares, and level-journey bar chart Y-axes) instead of displaying hundreds or thousands of hours.
- **10-Tab Streamlined Primary Sidebar (`UI/Shell.lua`)**:
  - Reorganized navigation into 10 clear top-level chapters (`Overview / Journey / Dungeons / PvP / Armory / Collections / Reputation / Gold / Achievements / Warband`) with full backward-compatible slash/alias support.

### Fixed
- **Multi-PC Merger & SavedVariables Safety (`backend/azeroth_chronicle/merger.py`, `Core/Core.lua`, `Systems/Tracker.lua`)**:
  - Preserved all v1.2.6–v1.6.0 fields with forward pass-through and rolling backups during multi-PC merges; hardened secret-value handling and logout flush safety.
  - Shortened the `爆本窗口` KPI label on the Boss Wall to eliminate overlap with the `安全` badge.

## [1.5.0] - 2026-12-03

### Added
- **Living RPG Codex Visual Overhaul & 2-Level Accordion Sidebar (`1080×680`)**:
  - Expanded main window to a spacious `1080×680` layout (`854×600` content canvas) and moved all secondary view sub-tabs into a clean collapsible **2-level left accordion sidebar**, freeing full vertical canvas space on every chapter.
  - **Hero Codex 3D Cover (`行者小传`)**: Live 360° rotatable 3D character pedestal (`PlayerModel`), 3 wearable wax-seal slots, auto-narrated daily adventure chronicle, and a clickable Lv.1–60 Adventure Ribbon linking directly to each level's 3D gear snapshot.
- **Time Mirror — Lv.1–60 Level Gear Snapshots (`时光试衣镜` / `/ft snap [level|now]`)**:
  - Passively snapshots all 19 paperdoll slots, transmog appearance IDs, average iLvl (`C_Item`), and max HP on every level-up (plus debounced gear updates & transparent non-destructive historical backfill).
  - Classic C-key 19-slot paperdoll with native Blizzard tooltips, `新` upgrade diff badges, live 3D `DressUpModel` try-on of past outfits, and an animated **1 → 60 Gear Transformation Replay**.
- **Interactive 3D Transmog & Outfit Studio (`幻化试衣间` / `/ft studio`)**:
  - Dedicated 14-slot clickable 3D dressing room with live `DressUpModel` (`MAINHANDSLOT` / `SECONDARYHANDSLOT` dual-wield & shield support) and 1-click Hide Helm / Hide Cloak toggles.
  - **Floating Searchable Equipment Picker**: Click any slot to open a non-obstructive right-docked picker with real-time multi-keyword search, `All / Collected / Uncollected / Worn` filters, dynamic weapon sub-type filters, and instant live 3D try-on without covering your character.
  - **1-Click Set Templates & Account-Wide Saved Outfits**: Try on full Blizzard `C_TransmogSets` templates or your own Lv.1–60 Time Mirror snapshots in one click, remix any individual slot, and save/load/overwrite/delete custom outfits in `ForeverTaleDB.savedOutfits`.
- **Full-Page Weapon & Gear Evolution Lineage + Full-Page 3D Mount Museum (`武器进化谱系` / `3D 坐骑展馆`)**:
  - Dedicated chronological Lv.1–60 slot evolution timeline merging `gearCatalog`, `levelSnapshots`, and `charSheet`, displaying generations, iLvl climb (`+Δ`), beloved Heirloom MVP, live 3D handheld weapon try-on, and 1-click jump to that level's Time Mirror snapshot.
  - Dedicated full-page 4×4 (16 mounts/page) 3D Mount Museum with a `316×376` rotatable 3D pedestal and 1-click summon.
- **Zoomable Native Blizzard Dual-Continent Atlas & Whole-Zone Geographic Heatmaps (`山河行纪` / `/ft deathmap`)**:
  - Renders authentic Blizzard world/continent/zone map tiles (`C_Map.GetMapArtLayers` / `GetMapArtLayerTextures`) and live zone coordinates (`C_Map.GetMapRectOnMap`), including WoW Forever's 4 exclusive zones (`河林` / `海加尔山` / `辛德拉` / `泽风岛`).
  - Smooth cursor-centered **mouse-wheel zoom (`100%–300%`)**, left-drag panning (drag-only `OnUpdate`, zero idle cost), right-click reset, and floating `- / 100% / +` controls.
  - **3 Interactive Lenses**: Exploration Conquest (`探索制霸`), **Quest & Footprint Whole-Zone Heatmap** (`任务 & 足迹热力`), and **Death Heatmap** (`死亡修罗场`) shaded across real Blizzard zone polygons via `C_Map.GetMapHighlightInfoAtPosition`; click any zone in Death Heatmap to zoom into its real Blizzard zone map with additive hotspot clouds at exact outdoor `(x, y)` death coordinates.
- **45-Line / 212-Tier 5-Tier Evolving Wax-Seal System (`45 枚五阶火漆印章簿` / `/ft stamps`)**:
  - Replaced flat stamps with 45 multi-tier progression lines spanning 212 collectible stars across 5 metallic tiers (**Bronze → Silver → Gold → Amethyst → Legendary Ember-Gold**), each with bespoke evolving titles & flavor copy (e.g. Mount line: `初试鞍马 → 轻骑游侠 → 策马奔腾 → 皇家御马官 → 万骥之主`), Collector Mastery Ranks, clickable full-ladder Progression Dossiers, 1-click guild sharing, and silent Tier-Up celebration banners.
- **Goblin Treasury Vault, Quest-ID Ledger Tooltips, Chinese Gold Formatting & In-Game Feedback**:
  - Dynamic tilted brass balance scale, Mount Dream Fund chest, full Chinese `xx金xx银xx铜` currency formatting, Quest ID/title/XP capture with native `GameTooltip:SetHyperlink` in Gold Ledger (including retroactive matching), 6 Master Heritage Pillars with 65 real Blizzard achievement icons, 3D Campfire Warband roster, and 1-click copyable CurseForge / GitHub feedback links (`/ft feedback`).

### Changed
- **Professional 4-Layer Modular Architecture**: Reorganized the addon cleanly into `Core/`, `Locales/`, `Systems/`, `UI/` (`Shell.lua`, `Widgets/`, `Dialogs/`, `Views/`, `Drilldown/`), and `Tools/`, shrinking the main UI shell by 85% (`UI.lua` 4,530 lines → `UI/Shell.lua` 692 lines) and removing 446 lines of unreachable v1 legacy code with 100% SavedVariables compatibility.

## [1.4.0] - 2026-12-02

### Added
- **Unified 3-Level Drill-Down Architecture & Breadcrumb Navigation (`Drilldown.lua`, `DrilldownViews.lua`, `DeepData.lua`)**:
  - Upgraded all 7 chapters from flat Level-1 dashboards into interactive **Level 1 -> Level 2 -> Level 3** workflows with clickable gold-hover KPI cards, clickable bar charts, clickable rows, breadcrumb trails (`[ < Back ]`), and lazy on-demand scanning (zero login/combat overhead).
  - **Armory Deep Views**:
    - **Mounts Codex**: Breakdown by acquisition source & movement type, filters (`All` / `Collected` / `Uncollected` / `Missing Drops` / `Favorites`), lore/source tooltips (`GetMountInfoExtraByID`), and non-combat 1-click mount summoning (`C_MountJournal.SummonByID`).
    - **Wardrobe Deep View & Classic Sets Radar**: Browse both collected and missing appearances per category with source-type filters, 1-click Blizzard Dressing Room preview (`DressUpItemLink` / `DressUpVisual`), Shift-Click chat linking, plus a `C_TransmogSets` "1–2 pieces missing" radar (gracefully guarded when unavailable).
    - **Pet Ecology & Toy Box**: 10-family pet breakdown with tradeable filter & 1-click summon (`SummonPetByGUID`); full searchable/filterable Toy Box with native `SetToyByItemID` tooltips.
    - **Per-Slot Lv.1–60 Gear Lineage**: Click any Heirloom or swap entry to inspect the full Lv.1–60 weapon/armor upgrade lineage for that slot with Dressing Room preview.
  - **Journey, Treasury & Chronicle Archive Deep Views**:
    - **Level Slice Dossier**: Click any level bar in Wanderings to inspect that level's exact zone breakdown, quests completed, gear upgrades, gold net flow (clickable to that level's ledger), deaths, flights, and milestones.
    - **Zone Dossier & Complete Flight Log**: Click any zone for visit span, quests/deaths/loot/flights here, and missing official exploration subzones with 1-click HUD pinning; click Flight Log for complete route stats & chronological flight records.
    - **Gold Transaction Ledger**: Click any gold KPI, category bar, or level bar to drill into filterable transactions (`All` / `Income` / `Expense` / Category / Level) plus Top 8 largest single incomes & expenses.
    - **Complete Chronicle Archive**: Filter milestones & notes across 7 categories + keyword search, edit custom notes inline, and pin any custom note as the featured quote on your Travel Postcard.
  - **Life Saga Cross-Referenced Dossiers**:
    - **30-Boss Dossier <-> Companions Bidirectional Link**: Click any boss on the 30-Boss Wall to inspect official kills, local encounter logs, and **teammates who ran that instance/boss with you** (clicking a teammate drills straight into Level 3 Companion Dossier!), plus 1-click Goal creation.
    - **Companion, Rival, Reputation & Profession Dossiers**: Full shared dungeon frequency & cross-alt history, inline memo editing, exact reputation points remaining to next standing & Exalted (linked to WoW Forever's 4 BG Exalted Heritage points!), and profession sprint linked to Profession Master Heritage challenges.
  - **Heritage 65-Point Pillars & 43-Zone Atlas**: Click `Pillars >` in Heritage to inspect the 6 official Legacy Point pillars side-by-side with the 43-zone Eastern Kingdoms / Kalimdor / "1–3 Subzones Left" radar and Level-3 criteria detail.
  - **Offline Alt Inspector (`群英族谱`)**: Passively caches each character's 17 equipped slots (with real Blizzard `SetHyperlink` tooltips!), bag space, professions, and unexpired weekly raid lockouts (`GetSavedInstanceInfo`) so you can inspect any alt's full gear & raid CDs without relogging.
- **Dungeon & Party Companions Ledger + "Old Friend Reunion" Reminder (`Companions.lua` / `/ft allies`)**:
  - Passively tracks 5-player party and PvE raid teammates (strictly excluding battlegrounds and arenas, 100% backward-compatible with existing `partyTime` saves), recording exact dungeon/raid names (`GetInstanceInfo`), distinct run counts (auto-coalescing corpse runs within 2 hours), bosses killed together, and online hours together.
  - **Cross-Character Reunion Reminder**: When you group up again with a past teammate after ≥ 6 hours (next day, next week, or months later — even on an alt on the same realm & faction!), ForeverTale softly notifies you via top pill toast and chat showing when and which dungeon you last ran together plus your custom note. Large raids (`>= 5` reunited allies) automatically batch into a single compact summary line to prevent chat spam.
  - Added the **`战友` (`Allies`)** sub-tab inside **Life Saga (`艾泽浮生录`)** with All / Dungeons-only filter, hover dungeon-run history tooltips, 1-click personal memos, `/ft allies [note <name> <note>|test]`, `/ft alert reunion`, and a Settings toggle (`alertCompanionReunion`).
- **Live Client API & Data-Consistency Audit Tool (`/ft audit`)**:
  - Added read-only `Audit.lua` (`AC.RunClientAudit()` / `AC.ShowAuditDialog()`) to inspect live client build info, complete Blizzard statistics & Legacy category trees, candidate `C_*` namespaces and API availability (incl. `C_TransmogSets`, `GetMountInfoExtraByID`, `DressUpItemLink`, `SummonByID`), and ForeverTale self-consistency reconciliation — displayed in a copyable modal and persisted to `ForeverTaleDB.auditReport`.

### Changed
- **Heritage 65-Point vs 43-Zone Split (`薪火传承`)**: Split the raw 111-item list into exact **Legacy Points (`X / 65`)** matching WoW Forever's native `Y` panel and **Single-Zone Exploration (`Y / 43`)** (adding `河林 / Riverglades`, `海加尔山 / Mount Hyjal`, `辛德拉 / Shen'dralas`, and `泽风岛 / Zephras Isle`).
- **Unified Lifetime Data Truth & Online-Consistent Time**: Unified lifetime Kills / Deaths / Quests across Overview, Postcard, Goals, and `/ft stats` directly to Blizzard official server statistics (no longer displaying hidden-flag `GetAllCompletedQuestIDs()` counts); labeled Treasury explicitly as Tracked Income/Expense/Net with hover source tooltips; aligned time tracking with `/played` (removed AFK pause, logged capital sessions while keeping wilderness footprints clean, rolled indoor halls up to parent zones); replaced linear `旅途 X%` on Travel Postcard with honest `Lv.X / 60`.

### Fixed
- **Open-World PvP Rivals Hardening**: Scoped automatic PvP deaths, Honor Kill entries, and crimson proximity alerts strictly to Open World (excluding battlegrounds, arenas, and innocent bystanders; crimson alerts only fire for rivals who killed you or were manually pinned).
- **Collections, Boss First-Kill, Gold Ledger & Recipe Accuracy**: Filtered opposite-faction mounts out of `C_MountJournal` totals; guarded Boss 1st-Kill celebrations against pre-install farm bosses via official stats + 2s XP-kill deduplication; upgraded Gold Ledger with `TRADE_SHOW/CLOSED` (`trade`), 2s timed quest-reward window, and zero-taint `GetInboxInvoiceInfo` AH mailbox payout detection (`ah`); matched profession recipes by name first; removed dead legacy NPC-nemesis code.

## [1.2.6] - 2026-12-02

### Fixed
- **Armory Heirlooms Origin Attribution (`传家宝寿命`)**:
  - Distinguished pre-existing baseline gear already worn on initial login (`originType = "baseline"`) from newly looted (`"loot"`) and newly equipped (`"equip"`) items so pre-install gear no longer falsely claims it was looted in your initial login dungeon/city.
  - Added idempotent `Armory.HealLegacyOrigins` to automatically migrate existing saved baseline batches cleanly without losing accumulated worn time or kills.
  - Added lightweight zero-CLEU `CHAT_MSG_LOOT` self-loot tracking so dungeon/world drops equipped later back in town still accurately credit their true drop zone (ignoring party members' loot).
  - Added a live green `Equipped` (`佩戴中`) indicator on actively worn items in the Heirloom Ranking list.
- **Boss Wall Compatibility & Top-Left Sidebar Version Truncation**:
  - Fixed top-left sidebar version label (`v1.2.6` + `更新日志 >` / `Changelog >`) so it never clips or collides with the Changelog button in Chinese or English.
  - Harmonized Boss Wall field lookup (`b.boss or b.bossName`) and dynamic `AC.MEDIA_PATH` texture resolution.

### Changed
- **Refined Chinese Copy (`旅行手账`)**: Standardized player-facing Chinese addon title & references cleanly to `艾泽拉斯旅行手账`.

## [1.2.5] - 2026-12-02

### Added
- **Configurable Auto-Screenshot on Key Moments (`高光时刻自动截图`)**:
  - Added a unified, zero-CLEU, zero-taint auto-screenshot scheduler (`AC.TryAutoScreenshot`) with an opt-in master toggle (default **OFF** to respect disk space; preserves legacy `/ft screenshot` opt-ins seamlessly) and a **10-second anti-spam cooldown** without hiding the game UI.
  - Six independently configurable triggers in Blizzard Settings (`ESC -> Options -> AddOns -> ForeverTale`) and via `/ft screenshot [on|off|status|level|boss|allboss|pvp|revenge|heritage]`:
    1. **Level-Up Moment** (`0.4s` delay to capture the level-up burst)
    2. **Dungeon/Raid Final Boss First Kill** (`1.0s` delay)
    3. **All Dungeon/Raid Boss Kills** (`1.0s` delay, opt-in)
    4. **First Open-World PvP Kill per Enemy Player** (`0.5s` delay; strictly excludes battlegrounds, arenas, and instances, tracking battleground kills separately so an opponent's first open-world defeat always counts once without repeating)
    5. **Open-World Rival Revenge** (`0.5s` delay; strictly open-world only)
    6. **Heritage Achievements & Zone Exploration** (`0.8s` delay)
  - Automatically tags matching milestones with `screenshotTag` (`MMDDYY_HHMMSS`) for easy correlation with WoW's `Screenshots/` directory.
- **In-Game Changelog & Once-Per-Version Update Popup (`Changelog.lua` / `/ft changelog`)**:
  - Automatically displays a dark-gold **"What's New"** release-notes popup after login whenever a new version is installed (account-wide once-per-version tracking, combat-deferred so it never interrupts combat, toggleable in Settings via `showUpdatePopup`).
  - Added a full scrollable multi-version release history viewer accessible anytime from the main UI sidebar version badge (`更新日志` / `Log`), Blizzard Settings (`查看更新日志`), or `/ft changelog` (preview popup via `/ft changelog popup` or `/ft test changelog`).

### Changed
- **Scrollable Blizzard Settings Panel**: Upgraded `Settings.lua` to a mouse-wheel scrollable canvas so all options remain neatly accessible without clipping at any UI scale.
- **Cleaner Classic/Forever `.toc` Interface List**: Scoped `## Interface` cleanly to `16001, 16000, 11508` (WoW Forever `1.60.1` & Classic Era `1.15.8`) so addon managers categorize ForeverTale accurately.

## [1.2.4] - 2026-12-02

### Fixed
- **PvP Rivals Detection & Honor Kill Capture (`江湖恩怨录`)**:
  - Unified opposite-faction player detection (`UnitIsEnemy` / `UnitCanAttack` / opposite `UnitFactionGroup`) so unflagged enemy-faction players are also reliably recognized for manual `+ Target` / `/ft rival` and full-screen proximity alerts.
  - Added zero-CLEU `UNIT_TARGET` and `PLAYER_REGEN_DISABLED` combat hooks plus live `C_NamePlate.GetNamePlates()` / `focus` / `mouseover` / `party*target` scanning on death so ambushes (even while targeting an NPC mob or after the attacker vanishes) are accurately attributed within a 60s window.
  - Fixed `zhCN` positional `%1$s` Honor Kill parsing and auto-logged first-time PvP victories (`1W 0L`) into the Rivals ledger; added `/ft rival status` diagnostic helper.
- **Upgrade Settings Preservation**:
  - Removed the one-time `guildAnnounce` upgrade override so existing players who explicitly disabled guild announcements keep their saved `false` preference across upgrades (fresh installs still default to `true` with clear local `/ft announce off` tips).

### Added
- **CurseForge Project Integration**: Added `## X-Curse-Project-ID: 1844755` for automated multi-platform releases.

## [1.2.3] - 2026-12-01

### Changed
- **Unified Global Brand (`ForeverTale`)**: Standardized the addon name strictly to `ForeverTale` across all in-game panels, guild announcements (`[ForeverTale]`), Settings, Postcard, and companion tools for consistent discoverability worldwide.
- **UI & Visual Polish**: Eliminated text truncation across Overview, Life Chronicle, Armory, Travel Postcard, and Settings; added 1-click `×` deletion for custom journal notes; upgraded Heritage criteria prefixes to clean `○` / `★` bullets; improved Heirloom row spacing and Settings layout alignment.

### Fixed
- **Leveling Split Bar Chart**: Fixed off-by-one X-axis labeling so completed levels display their actual level (`26 | 27 | 28*`) without duplicating the current level.
- **Armory Memory & Armor Display**: Switched Wardrobe summary scan to O(1) `GetCategoryTotal` / `GetCategoryCollectedCount` (eliminating multi-MB eager appearance table allocations), added lazy item-name loading via `C_Item.RequestLoadItemDataByID`, and added a worn-armor catalog fallback when server armor transmog totals are unavailable.
- **Boss Wall Dual-Source Sync**: Merged Blizzard `[消灭首领]` statistics with ForeverTale's `bossFirstKills` (including localized alias matching such as `巴吉尔·特雷德` ↔ `巴基尔·斯瑞德`) so cleared final bosses always light up.
- **Legacy Mob Revenge & PvP Rank**: Removed legacy NPC-mob `nemesis_revenge` milestones (reserving revenge strictly for enemy-faction players in PvP Rivals) and normalized `"Unranked"` cleanly in Chinese locale.

## [1.2.2] - 2026-12-01

### Added
- **Bespoke ForeverTale Brand Emblem (`Media/Logo.tga`)**:
  - Replaced the generic WoW book icon with a custom hand-painted obsidian-and-gold traveler's chronicle emblem featuring a glowing infinity compass & golden quill across the Blizzard AddOn list (`## IconTexture`), sidebar header, Overview hero bar, Travel Postcard seal, and milestone banners.

### Changed
- **Final-Boss-Only Celebration Popups & Broadcasts**:
  - Boss first-kill ceremony modals, auto-screenshots, and guild announcements now trigger strictly on **dungeon & raid final bosses (尾王)** — dynamically matched against all 30 Blizzard `[消灭首领]` bosses (including all 8 WoW Forever original final bosses) plus a Classic 5-man/raid fallback table. Intermediate bosses are still logged silently without interrupting gameplay.
- **Guild Milestone Announcements Default-ON with Polite Chat Tips**:
  - Enabled `guildAnnounce` by default (with 20s anti-spam cooldown) and added clear local-only chat tips on login and first session broadcast showing how to disable anytime (`/ft announce off` or Settings).

## [1.2.1] - 2026-12-01

### Changed
- **Classic Scroll Navigation Theme (`典籍手卷风`)**:
  - Unified all sidebar chapters into evocative scroll-chronicle titles in both Chinese (`行者小传` / `山河行纪` / `行囊金簿` / `兵器谱` / `艾泽浮生录` / `薪火传承` / `群英族谱`) and English (`Chronicle` / `Wanderings` / `Treasury` / `Armory` / `Life Saga` / `Heritage` / `Lineage`).
  - Updated onboarding copy and overview links to match the unified chronicle theme.

## [1.2.0] - 2026-12-01

### Added
- **PvP Rivals Ledger (`江湖恩怨录` / `/ft rival`)**:
  - Tracks real **enemy-faction players** (zero `COMBAT_LOG_EVENT_UNFILTERED`, zero taint, zero combat overhead) — automatically logs enemy players who kill you in the world, supports 1-click `+ Target` (`+ 记目标`) or manual `/ft rival <name> [note]` watchlist entries with custom notes, records head-to-head `W / L` scores, and celebrates revenge kills (`CHAT_MSG_COMBAT_HONOR_GAIN`) with milestone logging, golden banner, and optional guild announcement.
- **Full-Screen Crimson Proximity Alert (`宿敌现身全屏高亮预警`)**:
  - Whenever a recorded enemy-faction rival enters your nearby view (`NAME_PLATE_UNIT_ADDED`, `UPDATE_MOUSEOVER_UNIT`, or `PLAYER_TARGET_CHANGED`), fires a combat-safe, click-through **3-layer full-screen crimson edge pulse** + **top-center crimson alert banner** (class-colored name, level/class/guild, head-to-head record & your note) + **Blizzard raid warning sound** (with 30s per-rival anti-spam cooldown, Settings toggle `alertRivalRadar`, and instant `/ft test rival` preview).
- **Multi-PC Lossless Sync for Rivals**: Extended `forevertale-sync` CRDT merger to losslessly merge `rivals` entries across machines.

## [1.1.0] - 2026-12-01

### Added
- **Azeroth Life Chronicle (`艾泽拉斯生活志`) with Daily & Level Deltas**:
  - Unlocks all 197 native WoW Forever `1.60.1` Battle.net statistics (removing the 60-item cap) and captures lightweight daily & per-level snapshots to show green `+Today` / `+Level` growth deltas unavailable in Blizzard's native UI.
  - Visualizes your **Lv.1-to-Now Lifetime Gold Breakdown** (Quest / Loot / Vendor / Auction House ratio bars, peak gold held, daily avg, AH trades, travel & mail spend) alongside the **Azeroth Life Details Wall** (wilderness camping frequency, favorite bandages & field supplies, memorable deaths like drowning/falls/Hogger, quests kept vs abandoned, critters, disenchanting & social emotes).
- **30-Boss Dungeon & Raid Wall (`副本首领墙` / `/ft bosses`)**:
  - 3-column collectible boss wall tracking all 22 Classic dungeon/raid bosses (RFC & Deadmines to Stratholme & Onyxia) plus 8 WoW Forever original bosses (Lordaeron, Dalaran, Hyjal, etc., marked with a teal accent bar), with Cleared / Pending filters and live kill counts.
- **Account-Wide Career Totals (`战网全角色生涯总账`)**:
  - Aggregates lifetime mobs slain, wilderness camps, lifetime gold earned, and deaths across all alts in the Roster tab, highlighting family superlatives (Top Slayer / Top Camper / Top Earner).
- **Personal Goal Mode (`+ 设目标` / `/ft goal`)**:
  - Set auto-tracked personal goals (Save `100g` / `1000g`, Net Earn `50g`, Boss Wall, Heritage, Wilderness Camps, Mobs Slain, Professions, Reputations) and pin them straight to the Companion HUD ring with live progress, ETA, Shift+Right-Click view toggle, celebration banner, timeline archiving, and completed goals history.
- **Max-Level Lv.60 Endgame HUD Mode**:
  - Automatically switches at max level (Lv.60) so dead XP/ETA fields disappear — ring tracks Heritage completion %, line 2 shows `Heritage X/Y · Bosses X/30`, and line 3 tracks live daily official mob/camp deltas & session gold.
- **Tasteful Guild Announcements & 1-Click Share (`/ft share`, `/ft announce`, Postcard `Share to Guild`)**:
  - Optional opt-in guild chat celebrations (with 20s anti-spam cooldown) for Level-Ups, Heritage unlocks, Boss first kills, and Personal Goal completions, plus a 1-click `Share to Guild` button on the Travel Postcard and Settings panel.
- **Direct Official Recipe Counts**: Reads Blizzard's native recipe count statistics directly into the merged `Rep & Profs` (`声望与专业`) dual-column view without needing to manually open profession windows.

### Changed
- **Focused Navigation & Upgraded Travel Postcard**: Removed the redundant `Nemesis & Allies` (`宿敌与战友`) tab; upgraded Overview's bottom-left card and the shareable **Travel Postcard** to showcase Mobs Slain, Wilderness Camps, Boss Wall progress, Lifetime Gold, and Azeroth Life Highlights.
- **Companion HUD Ring**: Ring center now displays live **XP percentage** (`64%` / `MAX`) with a crisp `Lv.27` subtitle beneath it.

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
- Rebranded to **ForeverTale** with `/ft` primary slash command (keeping `/ac` compatibility) and seamless SavedVariables migration.
- Redesigned UI around personal travel journaling (`Overview`, `Zones & Flights`, `Nemesis & Allies`, `Gold Ledger`, `Heritage`, `Roster`) and upgraded the museum-grade **Travel Postcard** with one-click Clean Screenshot mode.
