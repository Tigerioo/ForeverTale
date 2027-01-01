# Changelog — ForeverTale (Retail 11.x / 12.0 Midnight)

All notable changes to **ForeverTale (Retail Edition · 艾泽拉斯永恒手账 正式服)** are documented in this file.

## [0.4.5-retail] - 2027-01-01

### 商栈积分修复与稀有掉落大字提醒

1. 修复旅行者日志已完成活动全部显示 +0 的问题。积分缺失时按活动补查，暂时查不到时显示「待同步」。
2. 稀有掉落自动计次后，屏幕上方会显示 8 秒大字提醒。点击「大喊 /y」才会向附近玩家发送，可在设置中单独关闭提醒。
3. 修复大秘境结算漏记和跨赛季统计混入的问题，补充地下堡伙伴等级、名望及评级 PvP 的刷新。
4. 修复赛季货币进度和战团银行余额刷新。读取金币失败时不会记作支出，装备链接未加载时暂缓快照。
5. 改善坐骑、宠物、玩具和宏伟宝库数据延迟返回时的显示，修复仅学习第二专业时的漏记。

更新后输入 /ft 打开手账，在「藏品与怨念 → 本月商栈」查看每项活动的积分。

## [0.4.0-retail] - 2026-12-03

### Added — Living 3D Retail Codex (活体 3D 正式服手账首发)
- **Unified Brand `ForeverTale` (CurseForge Project `1844755`)**:
  - Unified Retail and Classic/Forever under **ForeverTale (`艾泽拉斯永恒手账`)** with consistent `/ft` and `/forevertale` slash commands (plus `/at` convenience alias), independent Retail SavedVariables (`_retail_/WTF/.../ForeverTale.lua`), and automatic CurseForge flavor routing.
- **Spacious `1080×660` Codex Shell & 2-Level Collapsible Accordion Sidebar**:
  - Organizes all module sub-views cleanly into the left collapsible sidebar with a generous `854×600` main canvas, saved window position (`uiPos`), Warband character dropdown switcher, and `MEDIUM` strata (`SetToplevel`) so native Blizzard windows never open behind the journal.
- **3D Hero Codex Cover (`行者小传`)**:
  - 360° rotatable `PlayerModel` pedestal (zero idle CPU — drag-only `OnUpdate`), 3 wearable Wax-Seal medallion slots, auto-narrated daily travel chronicle, clickable KPIs, weekly snapshot, wilderness footprints, and highlights timeline.
- **Interactive 3D Transmog & Outfit Studio (`/ft studio`)**:
  - 13 visible C-key paperdoll slots flanking a live 360° `DressUpModel` with Hide Helm/Cloak toggles, non-obstructive right-docked searchable per-slot gear picker (`All / Collected / Uncollected / Worn`), 1-click Blizzard `C_TransmogSets` templates, and account-wide saved outfit plans.
- **Full-Page 3D Mount Museum (`/ft museum`)**:
  - 4×4 paginated mount gallery with search & source/collection filters paired with a large 360° rotatable 3D mount pedestal (`PlayerModel:SetDisplayInfo`), 1-click summon, Blizzard Dressing Room preview, and 1-click Grudge Ledger tracking.
- **Season Gear Time Mirror (`/ft mirror` & `/ft snap`)**:
  - Passively snapshots all 16 gear slots on major ilvl jumps (`+5`), level-ups, Great Vault gear claims, or manual capture — featuring C-key paperdoll inspection, green `"新"` upgrade diff badges, 3D try-on, and animated outfit replay.
- **30-Line 5-Tier Evolving Wax-Seal Book (`/ft stamps`)**:
  - 30 Retail-native progression lines across 5 tiers (`凡铜 → 秘银 → 鎏金 → 紫晶 → 传世赤金`, 150 collectible stars) covering Mythic+/Raid/Vault, Collections & Grudge, Exploration & Feats, Wealth & Life, and Warband Glory, with Collector Mastery Ranks, Progression Dossier, 3 wearable cover seals, and guild sharing.
- **Zoomable Native Blizzard Retail Atlas & Heatmaps (`/ft atlas`)**:
  - Auto-detects the current expansion continent with quick presets (Khaz Algar, Dragon Isles, Eastern Kingdoms, Kalimdor, Azeroth), renders real `C_Map` art tiles with smooth `100%–300%` cursor-centered wheel zoom & drag-only pan, and switches across Exploration Conquest, Footprint Heatmap, and Outdoor Death `(x, y)` Heatmap lenses.
- **Cross-Warband "Old Friend Reunion" (`/ft allies`)**:
  - Zero-CLEU `GROUP_ROSTER_UPDATE` teammate archive (excluding BG/Arena) that warmly notifies you when re-meeting a dungeon/raid companion after ≥6 hours across any Warband alt (auto-batched when ≥5 allies join in a raid), complete with personal memos and shared instance history.
- **Campfire Warband 16-Slot C-Key Paperdoll (`战团族谱`)**:
  - Top clickable Warband roster strip with live 3D `PlayerModel` for the online character, Wax-Seal class emblem for offline alts, 16-slot native `GameTooltip` equipment inspection, dual professions with icons, and weekly Vault & Grudge CD checks.
- **Day-1 Pre-Install Historical Engines & 16 Level-2/3 Drilldowns**:
  - Official Blizzard raid boss kill sync in the Cross-Warband Grudge Ledger (zero double-counting), Lifetime Wealth Ledger, Lifetime Fun Encyclopedia, Honor Wall (AOTC / CE / KSM / Feats / Legacy) & 1-click Title Closet, Near-Complete Transmog Sets & Achievement Opportunity Radar, Great Vault 3×3 matrix & attributed cashflow, Dual-Mode Travel Postcards, Dual-State HUD, In-Game Changelog popup (`/ft changelog`), and read-only Client Audit (`/ft audit`).

### Technical Compliance (WoW Retail 11.x / 12.0 Midnight)
- **Zero `COMBAT_LOG_EVENT_UNFILTERED`**, **zero removed templates**, `issecretvalue()` guards on all combat/event payloads, deferred LoadOnDemand `Blizzard_HousingDashboard` probe, zero idle `OnUpdate`, and full Chinese font glyph audit (zero missing `□` glyphs).
