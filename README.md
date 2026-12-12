<p align="center">
  <img src="docs/assets/forevertale-logo.png" width="128" alt="ForeverTale Emblem" />
</p>

# ForeverTale — Azeroth Travel Journal & Lifetime Stats

[![Release](https://img.shields.io/github/v/release/Tigerioo/ForeverTale?color=C89B3C)](https://github.com/Tigerioo/ForeverTale/releases)
[![CurseForge](https://img.shields.io/badge/CurseForge-1844755-F16436.svg)](https://wow.curseforge.com/projects/1844755)
[![License: MIT](https://img.shields.io/badge/License-MIT-C89B3C.svg)](LICENSE)
[![WoW Forever](https://img.shields.io/badge/WoW%20Forever-1.60.1-3B82F6.svg)](#)
[![Locales](https://img.shields.io/badge/Locales-enUS%20%7C%20zhCN%20%7C%20zhTW-10B981.svg)](#)

**Author**: **Tigerio**

**ForeverTale** is a lightweight, zero-taint **personal travel journal & lifetime adventure chronicle** crafted for **World of Warcraft Classic: Forever (`1.60.1`)**. It passively records your leveling splits, wilderness zone footprints, gryphon/wind rider flights, nemesis & revenge stories, golden companions, gold ledger, weapon/armor wardrobe & heirloom longevity, Battle.net career profile, and Heritage progress — turning your journey into a museum-grade keepsake journal and shareable **Travel Postcard**.

> **Zero Combat Overhead**: No `COMBAT_LOG_EVENT_UNFILTERED`, no idle `OnUpdate` loops, no protected API hooks, zero taint. Fully localized in **English (`enUS`)** and **Chinese (`zhCN` / `zhTW`)** with live `/ft lang [auto|zh|en]` switching.

---

## 工作区预览 / Preview

本节介绍当前源码的功能。下方截图和历史发布包对应各自标明的版本。运行 `bash scripts/build_release.sh` 可从源码生成含四个模块的压缩包。升级前请退出游戏，备份账号和角色的 `SavedVariables`。

| 我想做什么 | 从这里开始 |
| --- | --- |
| 确认客户端加载了哪个版本 | 输入 `/ft version` 查看当前运行的构建号和界面加载状态。使用软链接开发时，改完已有 Lua 文件后执行 `/reload`。若插件清单或模块目录发生变化，重启客户端后再核对。 |
| 对照任务、击杀和阵亡数字 | `/ft sources` 分项显示官方读数、本地累计与核验时间。官方明确返回的零有效。读不到时先保留上次有效值，其次使用本地记录。离线角色展示快照。 |
| 更换配色和字号 | `/ft config` → 阅读偏好，选择暮金、静海或高对比度。整窗可缩放至 85%、100%、115% 或 130%，会自动适配可用屏幕。可减弱动效或将窗口移回中央。 |
| 自己安排下一步 | 在阅读偏好中选自动、探索、副本、我的目标或关闭。用 `/ft quiet on` 暂停提醒、音效、自动截图和公会自动播报。记录继续，`/ft quiet off` 恢复原偏好。 |
| 整理随笔 | `/ft note` 记录，`/ft archive` 按分类、正文或地图检索。登录该角色后可编辑、置顶和确认删除。 |
| 控制分享范围 | 卡片默认只展示置顶随笔，也可选置顶或最新、全部隐藏。开启卡片隐私后会隐藏姓名、服务器、金币和随笔。截图仍包含周围游戏画面。公会分享按钮先预览文字，`/ft share guild` 和 `/ft share party` 直接发送。新安装默认关闭公会自动播报，已有设置保留。 |
| 清理旧明细 | 备份后输入 `/ft prune 120` 预览当前角色每类保留最近 120 条的影响。60 秒内用 `/ft prune confirm` 执行，或用 `/ft prune cancel` 取消。旧金币、地图与会话转为汇总，旧任务明细会删除，累计数和随笔保留。 |

本地阅读器支持选择存档、查看来源、浏览独立演示、调节字号及导出 Excel、Markdown 和 PNG。详见[本地阅读器与多机同步指南](backend/README.md)。旧存档缺少汇总时间边界时，跨设备合并可能无法判定重叠的流水，会优先保留原始记录。

The current source adds per-counter provenance, an editable archive and reading preferences. Guild announcements default to off for new installs. Existing choices are preserved. Postcards use pinned notes by default. The privacy switch hides name, realm, gold and notes on the card. Check the surrounding game screen before sharing a screenshot. See the [local reader guide](backend/README.md) for isolated demo data, sync and exports.

## Screenshots / v1.6.0 实机截图预览（十大菜单精选）

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/assets/screenshots/v1.6.0/01_overview.jpg" alt="总览 · 3D 行者小传" /><br />
      <sub><b>1. 总览 / Overview</b> — 3D 活体封面、佩戴印章、旅途手记与 Lv.1–60 成长轴</sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/assets/screenshots/v1.6.0/02_journey_atlas.jpg" alt="旅程 · 足迹热力地图" /><br />
      <sub><b>2. 旅程 / Journey</b> — 暴雪原版缩放热力地图、狮鹫航线与一键顺路探索导航</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/03_dungeons_guide.jpg" alt="副本 · 冒险指引与 34 首领墙" /><br />
      <sub><b>3. 副本 / Dungeons</b> — 34 首领打卡墙、战友录与必做任务链实时导航指引</sub>
    </td>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/04_pvp_world.jpg" alt="PvP · 三支柱作战中心" /><br />
      <sub><b>4. PvP</b> — 野外 / 战场 / 插旗三支柱、宿敌猩红雷达与官方战报</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/05_armory_time_mirror.jpg" alt="装备 · 3D 时光试衣镜" /><br />
      <sub><b>5. 装备 / Armory</b> — Lv.1–60 时光试衣镜快照、自由幻化试衣间与武器谱系</sub>
    </td>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/06_collections_mounts.jpg" alt="藏品 · 3D 坐骑展馆" /><br />
      <sub><b>6. 藏品 / Collections</b> — 4×4 亮金/暗钢坐骑图鉴墙、360° 3D 展台与宠物玩具</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/07_reputation_profs.jpg" alt="声望与专业" /><br />
      <sub><b>7. 声望 / Reputation</b> — 全艾泽拉斯阵营声望谱、商业专业与服务器精准配方数</sub>
    </td>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/08_gold_treasury.jpg" alt="金币 · 地精宝库与战网合库" /><br />
      <sub><b>8. 金币 / Gold</b> — 盈亏天平、坐骑梦想宝箱 ETA 与战网家族合库总金币</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/09_achievements_seals.jpg" alt="成就 · 66 枚火漆印章 2.0" /><br />
      <sub><b>9. 成就 / Achievements</b> — 66 枚五阶/光辉火漆印章、65 无限传承与生活统计</sub>
    </td>
    <td align="center">
      <img src="docs/assets/screenshots/v1.6.0/10_warband_paperdoll.jpg" alt="战团 · 离线双倍与 3D 巡检" /><br />
      <sub><b>10. 战团 / Warband</b> — 战网总资产、离线双倍推算、免小退 19 槽巡检与团本 CD</sub>
    </td>
  </tr>
</table>

<details>
<summary>English &amp; Legacy Gallery / 英文版实机截图归档（10 张）</summary>

- **English (`docs/assets/screenshots/en/`)**: `01_chronicle.jpg` · `02_wanderings.jpg` · `03_treasury.jpg` · `04_armory.jpg` · `05_life_saga_log.jpg` · `06_life_saga_rivals.jpg` · `07_life_saga_reprof.jpg` · `08_heritage.jpg` · `09_postcard.jpg` · `10_settings.jpg`

</details>

---

## English Overview

### Key Features
- **Chronicle (`行者小传`)**: Personal adventurer archetype, official `/played` total playtime, wilderness footprints, flights, unified official lifetime quests/kills/deaths (with source provenance tooltips), gold, Azeroth Life highlights, and your timeline of milestones & personal journal notes.
- **Wanderings (`山河行纪`)**: Per-level time bar chart & split breakdown, capital-excluded wilderness zone rankings (indoor halls auto-merged into parent zones), and Flight Master route archive.
- **Treasury (`行囊金簿`)**: Tracked income/expense category breakdown (with exact repair, trade, timed quest-reward, and AH mailbox payout attribution), gold trend by level, and top 8 largest single expenses.
- **Armory (`兵器谱`)**: Live native Wardrobe appearance progress (`C_TransmogCollection`), faction-accurate Mounts / Battle Pets / Toys collections, **Heirloom Longevity** (online hours worn, honest drop/equip origin, level span, kills accompanied), and Lv.1–60 Gear Upgrade Timeline.
- **Life Saga (`艾泽浮生录`)**: Turns all 197 Battle.net server-persisted statistics into an interactive **Azeroth Life Chronicle** (with daily/level `+delta` tracking, Lv.1-to-Now lifetime gold breakdown, wilderness camping, field supplies & memorable deaths), a **30-Boss Dungeon & Raid Wall** (22 Classic + 8 WoW Forever original bosses), **Dungeon & Party Companions (`同行战友录`)** with cross-alt **Old Friend Reunion Reminders** (reminds you when & which dungeon you last ran together weeks or months later!), **Open-World PvP Rivals Ledger (`江湖恩怨录`)** with **Full-Screen Crimson Proximity Alert**, merged **Reputations & Professions** with direct server recipe counts, and searchable full stats.
- **Heritage & Lineage (`薪火传承` / `群英族谱`)**: Exact **Legacy Points (`X / 65`)** matching WoW Forever's native `Y` panel + **Zone Exploration (`Y / 43`)** including Riverglades, Mount Hyjal, Shen'dralas, and Zephras Isle, smart nearby exploration radar, one-click pin to Companion HUD, and cross-character account career totals & superlatives.
- **Auto-Screenshot, In-Game Changelog & Live Audit (`自动留影` / `更新日志` / `/ft audit`)**: Opt-in key-moment auto-capture (Level-Up, Final Boss / All Bosses, Open-World first PvP kill per opponent & Rival Revenge — battlegrounds excluded, Heritage achievements; 10s anti-spam cooldown), an in-game version history viewer & once-per-version What's New popup, plus `/ft audit` for live client API & data self-consistency inspection.
- **Travel Postcard (`★ Postcard`)**: One-click Clean Screenshot mode that hides action bars/windows briefly and captures a double-gold-bordered keepsake card straight to `Screenshots/`.

### Quick Install
1. Download **`ForeverTale-v1.7.2.zip`** from [GitHub Releases](https://github.com/Tigerioo/ForeverTale/releases) (or via [CurseForge](https://wow.curseforge.com/projects/1844755)).
2. Extract all 4 folders — **`ForeverTale`**, **`ForeverTale_UI`**, **`ForeverTale_LocaleEN`**, and **`ForeverTale_Pets`** — into `World of Warcraft/_forever_/Interface/AddOns/` (`ForeverTale_UI`, `ForeverTale_LocaleEN`, and `ForeverTale_Pets` are Load-On-Demand and use 0 KB until needed).
3. Restart WoW Forever and enable **ForeverTale**.
4. Click the mini Companion HUD card or type **`/ft`** in chat (Switch UI language anytime with `/ft lang en` or `/ft lang zh`).

### Slash Commands
| Command | Description |
| :--- | :--- |
| `/ft` (or `/ac`) | Toggle ForeverTale Travel Journal |
| `/ft snap [level\|now]` | Open **Time Mirror** to inspect or capture Lv.1–60 3D gear snapshots |
| `/ft studio` | Open the **3D Transmog Studio** (slot picker, search, set templates & saved outfits) |
| `/ft stamps` | Open the **45-Line / 212-Tier Evolving Wax-Seal Book** |
| `/ft deathmap` | Open **Death Heatmap** & single-zone outdoor `(x, y)` hotspot zoom |
| `/ft feedback` | Open 1-click copyable CurseForge & GitHub community feedback links |
| `/ft poster` | Open the shareable Travel Postcard (with Clean Screenshot) |
| `/ft note [text]` | Jot down a personal journal note |
| `/ft goal [gold 100 Mount\|toggle\|clear]` | Set an auto-tracked personal goal & pin to Companion HUD |
| `/ft rival [<name> [note]\|test]` | Log an enemy-faction PvP rival (or preview full-screen crimson proximity alert) |
| `/ft allies [note <name> <note>\|test]` | Open Dungeon & Party Companions ledger, add teammate memos, or preview reunion alert |
| `/ft screenshot [on\|off\|status]` | Toggle configurable key-moment auto-screenshots (level-up, boss, open-world PvP/revenge, heritage) |
| `/ft changelog` | Open the in-game multi-version Changelog viewer |
| `/ft audit` | Run read-only live client API & data self-consistency audit report |
| `/ft share [guild\|party]` / `/ft announce` | Share a 1-line career card to Guild/Party or toggle auto guild celebrations |
| `/ft export` | Export a copy-ready Markdown travel recap |
| `/ft lang [auto\|zh\|en]` | Switch UI language (`auto`, `zh`, or `en`) |
| `/ft journey` / `gold` / `armory` / `profile` / `bosses` / `legacy` | Jump directly to any chapter (or 30-Boss Wall) |
| `/ft hud [on\|off\|lock\|fade\|dynamic\|demo]` | Toggle Companion HUD, lock position, combat fade, dynamic scene themes, or preview |
| `/ft minimap [on\|off\|reset]` | Toggle or reset the standalone draggable Minimap Button |
| `/ft guide [quests\|gear\|heritage]` | Open the Adventure Guidance Hub (live quest chains, class gear & Heritage picks) |
| `/ft explore [zone]` / `/ft clearnav` | Launch auto-advancing fog-gap exploration chain with rotating 3D Compass Arrow |
| `/ft nav [lines\|bridge\|status\|clear]` | Toggle WorldMap/Minimap road route lines, Polestar/SPF bridge, or inspect nav status |
| `/ft tooltip` | Toggle Gear Acquisition Time & Companionship History on item tooltips |
| `/ft pet [stables\|codex\|skills\|families\|tooltip]` | Hunter-only on-demand **Pet Codex** (`ForeverTale_Pets`, 0 KB on non-Hunters) & wild beast skill tooltips |
| `/ft config` / `/ft stats` | Choose colors, window scale, reduced motion and suggestions, or print a short summary |
| `/ft sources` | Compare the server snapshot, tracked totals and verification times |
| `/ft quiet [on\|off\|status]` | Pause automatic interruptions while continuing to record |
| `/ft archive` | Search the timeline and edit, pin or delete your notes |
| `/ft prune [N]` | Preview retaining the last N rows per category (default 120). Back up first. Use `/ft prune confirm` within 60 seconds or `/ft prune cancel`. |

---

## 中文介绍（ForeverTale · 艾泽拉斯旅行手账）

**魔兽世界无限服（WoW Classic: Forever `1.60.1`）与经典怀旧服（`1.15.8`）个人旅行手账与全维度冒险统计插件**——在后台零卡顿、静默记录你在艾泽拉斯走过的每一步，把漫长旅途沉淀成一份只属于自己的编年史手账。

### 核心功能
- **总览**：自动提炼你的专属冒险画像，一屏汇总游玩时长、野外足迹、航旅、历史任务与征战、财富、艾泽拉斯生活彩蛋与旅途随笔时间轴
- **足迹与航旅**：每级升级耗时柱状图与明细、自动排除主城并按大地图归并的野外足迹排行、狮鹫/双足飞龙航次与常飞航线
- **财富账本**：金币收支分类占比、各等级资产走势与单笔大额开销记录
- **兵器谱（装备与藏品）**：直连原生衣柜统计全服武器/护甲收集率、坐骑/宠物/玩具收藏、静默记录陪你最久的“传家宝”寿命与 1–60 级换装进化史
- **生涯档案（197 项战网官方数据重构 + 江湖恩怨）**：
  - **艾泽拉斯生活志**：每日/本级增量快照、1 级至今官方全周期财富结构条、野外露营频率、战地绷带/吃喝、奇葩死法（溺水/坠落/霍格）、任务洁癖、小动物与附魔分解
  - **30 位副本首领墙**：经典老本（怒焰/死矿→斯坦索姆/黑龙公主）+ 8 位无限服原创首领打卡图鉴
  - **同行战友录 & 故人重逢提醒**：静默记录 5 人本、团本与野外小队并肩队友的同打副本、首领与时长；隔日或跨月在另一座副本再遇老队友时，自动轻声提醒「上次何时与他一起打过哪个副本」（支持跨角色战网记忆与自定义战友备注）
  - **等级装备快照**。输入 `/ft snap 34` 查看对应等级，`/ft snap now` 抓拍当前等级。登录、升级和换装时检查 19 个装备栏位，每级保留最后一次可靠的整套记录。没有实拍的旧等级按穿戴范围和换装时间逐槽推算，未记录的部位标为「?」。时间栏显示当时到达该等级的时刻，推算结果只用于浏览，差异只比较两级都有证据的部位。
  - **江湖恩怨录**。输入 `/ft pvp`，在「野外 → 阵亡」查看非副本阵亡历史，包括怪物与环境伤害。死亡回顾能确认敌对玩家的致死一击和姓名时，自动记入恩怨录。没有可靠姓名时保留原记录，知道对手是谁可点「确认对手」，也能修改或撤销。官方累计可能重叠，无法用来补全旧记录的姓名。宿敌重逢预警和反杀高光仍可用。
  - **声望与专业**：全艾泽拉斯声望谱 + 服务器直读精准配方数
- **传承档案与战网家族**：传承进度查询、顺路探索提醒、一键钉选到屏幕小卡片，以及多角色跨号生涯总账与家族之最
- **高光时刻自动截图 & 游戏内更新日志**：支持在设置中按需勾选升级瞬间、副本尾王首杀 / 全部首领、野外首次击杀敌对玩家（排除战场、同对手首杀仅拍一次）、野外复仇反杀宿敌、传承成就自动留影（默认关闭、10 秒防连拍冷却）；新版上线全战网仅弹窗提醒一次，随时可点主面板左上角「更新日志」或输入 `/ft changelog` 查阅历代版本记录
- **旅行手账卡片**：一键隐藏按钮纯净截图，把时长、斩怪、露营、首领墙、最深足迹与生活彩蛋浓缩成暗金手账发群 / NGA / 小红书
- **双语支持（中 / 英）**：自动识别客户端语言，也支持游戏内输入 `/ft lang en` / `/ft lang zh` 一键切换

### 快速安装（30 秒上手）
1. 前往 [Releases](https://github.com/Tigerioo/ForeverTale/releases) 下载最新版 **`ForeverTale-v1.7.2.zip`**（或前往 [CurseForge](https://wow.curseforge.com/projects/1844755) 安装）。
2. 解压得到全部 4 个子插件文件夹：**`ForeverTale`**、**`ForeverTale_UI`**、**`ForeverTale_LocaleEN`** 与 **`ForeverTale_Pets`**，一并放入 `World of Warcraft/_forever_/Interface/AddOns/`（经典怀旧服放入 `_classic_era_/Interface/AddOns/`；后三者均为按需加载模块，平时未触发时 0 内存占用）。
3. 重启魔兽世界客户端，在插件列表勾选 **「ForeverTale · 艾泽拉斯旅行手账」**。
4. 游戏内点击屏幕小卡片，或输入 **`/ft`**（兼容旧命令 `/ac`）打开旅行手账主面板。

> **老用户平滑迁移**：若此前使用过旧版 `AzerothChronicle`，可运行 `scripts/migrate_savedvars.sh "<你的WoW目录>" "_forever_"` 将旧存档无损复制迁移至 `ForeverTale.lua`（原旧存档完整保留不删除）。

---

## Release History / 更新日志

完整历史记录请参阅 [CHANGELOG.md](CHANGELOG.md)（游戏内也可随时输入 `/ft changelog` 查看）：

| Version | Date | Highlights / 更新亮点 |
| :--- | :--- | :--- |
| **[`v1.7.2`](https://github.com/Tigerioo/ForeverTale/releases/tag/v1.7.2)** | 2026-12-12 | **资产峰值与流水核对**。区分余额峰值、累计收入和单笔收支。修复旧档重复扣款、野外阵亡重复和部分等级装备缺失。点击印章提醒可直接查看新印章。 |
| **[`v1.7.1`](https://github.com/Tigerioo/ForeverTale/releases/tag/v1.7.1)** | 2026-12-12 | **等级装备快照与野外恩怨录修复**。按等级查看整套装备和换装差异，区分实拍、历史推算与未知部位。野外 PvP 可查看阵亡记录、核对对手并撤销补记。新增数据来源页、外观与隐私选项，改进本地阅读器和多端同步。 |
| **`v1.7.0`** | 2026-12-09 | **四模块按需微内核 + 零黑框暗金引擎 + Atlas 2.0 + 全局速搜/NextAction + PvP 交互式甜甜圈饼图 + 后端 v1.7 全对齐**：主界面（`ForeverTale_UI`）与英文包（`ForeverTale_LocaleEN`）独立按需加载 + Schema v8 压缩与 `<1 KB` 切页缓存；上线零黑框 GPU 材质引擎与统一暗金风格、Atlas 2.0 三区交互地图、5 标签卡片设置控制台、总览战团快切卡片条、全局速搜（`/ft find`）、NextAction 智能推荐（含小号双倍满溢提醒）、野外 PvP 与 1v1 插旗职业配色交互式甜甜圈图；同步升级 Python 伴侣后端（PvP/猎宠 CRDT 无损合并、Web PvP 看板、Excel 新表、MCP 新工具）与自动化 CI 校验 |
| **`v1.6.2`** | 2026-12-08 | **双引擎道路折线导航（大地图/小地图）+ Polestar/SPF 公开 API 联动 + 暴雪 `1.60.1` 全图 549 探索点官方 DB2 坐标大修复**：彻底重写全艾泽拉斯 **43 图 / 549 处官方探索坐标**（修复 74 处偏差含暮色森林黎明森林/阳光树林/静谧花园/庄园、湿地恐龙岭、艾尔文石碑湖等，补齐 206 处缺失含河林/海加尔山/辛德拉，中英双语精确命中，并校准东瘟疫 `1.60.1` 新阿瓦隆扩图画布偏移）；新增 **295 节点 / 656 边内置双大陆路网与 A* 寻路**、**零污染大地图/小地图道路折线与逐段拐点转向指引**（支持缩放、旋转小地图、0% 空闲 CPU），以及 **Polestar / Shortest Path Forever 公开 API 自动联动**（`/ft nav [lines\|bridge\|status\|clear]`） |
| **`v1.6.1`** | 2026-12-08 | **猎人专属按需宠物图谱（`ForeverTale_Pets`）+ 分类传承成就图鉴 + 副本等级分层与适龄推荐 + 全局 `854×600` 专业排版升级**：新增同包按需加载子模块 **`ForeverTale_Pets`**（仅猎人加载、非猎人 `0 KB`，涵盖 17 家族、49 只明星/稀有猎宠 3D 展台与导航、13 技能 57 级抓捕、297 只野兽悬停提示与退役纪念堂 `/ft pet`）；**「无限传承」**彻底告别无标签灰圆墙，升级为 7 格分类图文卡片 + 实时搜索 + 全高条件/攻略档案；**「副本首领墙」**升级为 5 档推荐等级分层 + 可点击「当前 Lv.XX 适龄」KPI 与「★ 当前适龄」筛选；**「火漆印章」**升级内联五阶档案；修复 7 大视图黑边留白、精简文案并修复主面板遮挡系统设置窗问题 |
| **`v1.6.0`** | 2026-12-06 | **全维度冒险指引与 3D 导航罗盘 + 三支柱 PvP 中心 + 66 枚印章 2.0 + 动态 HUD 与小地图按钮 + 装备鼠标履历 + 全局天数换算**：首领墙扩充至 **34 位**（补全 4 座无限服新 5 人本）；新增 **冒险指引中心（`/ft guide`）** 与 **可拖拽 360° 旋转罗盘箭头 & 自动开雾连点（`/ft explore`）**；新增 **野外 / 战场 / 插旗三支柱 PvP 中心**；火漆印章升级为 **66 枚 2.0 体系**（45 经典 + 7 复合试炼 + 6 史诗总章 + 8 秘藏光辉）；新增 **动态场景 HUD**（副本/团本/战场/坐鸟主题与 5本/h、30本/24h 爆本预警）与 **独立小地图快捷按钮（`/ft minimap`）**；新增 **装备鼠标提示履历（`/ft tooltip`）**、**战网全角色总金币悬停明细与「金币最多」排序**、**4 分组全局音效引擎**、**离线双倍经验推算**，以及 **全插件满 24 小时自动换算为「天」** |
| **`v1.5.0`** | 2026-12-03 | **「一页一景」活体 3D 手账大改版 + 自由幻化试衣间 + 45 枚五阶印章 + 滚轮缩放全区域热力图 + 4 层模块化重构**：新增 `1080×680` 大窗体与左侧二级折叠菜单、**时光试衣镜**（1–60 自动抓拍全身 19 槽装备与 3D 变装回放 `/ft snap`）、**独立自由幻化试衣间**（14 部位点击弹搜索选装、经典套装/历史快照一键试衣与整套方案保存 `/ft studio`）、**独立整页武器进化谱系 & 4×4 3D 坐骑展馆**、**暴雪原版实景地图滚轮缩放拖拽 + 全区域地理边界热力图**（探索/任务热力/死亡修罗场单图精确坐标 `/ft deathmap`）、**45 线 212 阶五色火漆印章成长体系**、地精盈亏天平与中文 `金/银/铜` 展示、任务赏金原生 Tooltip、6 大支柱 65 真实图标星盘、内置 CurseForge/GitHub 反馈入口（`/ft feedback`），以及彻底的 4 层专业模块化代码架构重构 |
| **`v1.4.0`** | 2026-12-02 | **全模块三级下钻深度架构 + 同行战友故人重逢 + 数据口径全局统一**：7 大模块全面支持「总览 -> 专题分析页 -> 单条档案/游戏内联动」与面包屑导航（坐骑来源/未得/一键召唤、衣柜未收集/试衣间/套装雷达、10家族宠物与一键召唤、单栏位1–60进化链、单级成长切片、单图旅行档案、逐笔金币流水、30首领↔战友双向关联、不小退查小号17件原装装备与本周团本CD、编年史档案馆与手账金句置顶）；新增跨月故人重逢提醒、薪火传承 65点/43图精准拆分、官方统计统一口径与 `/ft audit` 只读审计工具 |
| **`v1.2.6`** | 2026-12-02 | 修复兵器谱「传家宝寿命」把装插件前老装备误标为首次建档地图的问题（自动无损修复老存档）+ 新增零 CLEU 本人拾取来源追踪与「佩戴中」实时标签；修复左上角版本号截断并统一中文文案为「旅行手账」 |
| **`v1.2.5`** | 2026-12-02 | 新增可配置「高光时刻自动截图」（升级 / 副本尾王与全部首领 / 野外首次击杀敌对玩家与野外复仇，自动排除战场、10秒冷却）；新增游戏内更新日志面板与每版一次的新版弹窗提醒；设置面板升级为可滚动画布 |
| **`v1.2.4`** | 2026-12-02 | 优化敌对阵营玩家识别与零 CLEU 偷袭归因（60s 窗口）、修复中文荣誉击杀解析与首胜记录、升级完整保留公会播报偏好、接入 CurseForge (`1844755`) |
| **`v1.2.3`** | 2026-12-01 | 全局品牌统一为 ForeverTale；升级柱状图修正、兵器谱 O(1) 内存优化与实穿护甲兜底、双源首领墙同步、随笔一键删除与全面排版打磨 |
| **`v1.2.2`** | 2026-12-01 | 上线手绘暗金罗盘羽毛笔专属徽标；副本首杀庆典弹窗与公会播报聚焦至副本与团本尾王 |
| **`v1.2.1`** | 2026-12-01 | 全套侧栏升级为典籍手卷风导航（行者小传 / 山河行纪 / 行囊金簿 / 兵器谱 / 艾泽浮生录 / 薪火传承 / 群英族谱） |
| **`v1.2.0`** | 2026-12-01 | 新增敌对阵营玩家「江湖恩怨录」与宿敌现身全屏猩红高亮预警（不拦截点击、30 秒冷却） |
| **`v1.1.0`** | 2026-12-01 | 解锁全部 197 项战网官方生涯统计与每日/本级增量、30 位副本首领打卡墙、个人小目标与满级 60 级 HUD、公会高光播报 |
| **`v1.0.0`** | 2026-12-01 | 中英双语实时切换、战网生涯档案直读、旅行手账一键纯净截图与多机同步基础设施 |

---

<details>
<summary>Optional Companion Tools / 进阶玩法（可选）：Excel Export, Multi-PC Sync & Local Web Dashboard</summary>

普通玩家仅安装游戏内插件即可享受完整功能。若希望导出 **12 工作表精装 Excel 明细**、在**多台电脑（Mac / Windows）间无损双向合并存档**，或在本地浏览器查看高清图表，可使用内置 100% 本机伴侣工具（绝不上传任何第三方云端）：

```bash
cd backend
uv sync --extra dev
uv run azeroth-web --port 8765
```

- **一键导出 12 工作表 Excel 明细 (.xlsx)**：
  ```bash
  ./scripts/export_excel.sh
  ```
- **多台电脑无损同步（私有 Git 仓库方案）**：
  1. 在 GitHub 新建私有仓库（如 `forevertale-sync-private`），在每台电脑 clone 到 `~/.forevertale-sync`。
  2. 退出魔兽客户端后运行一键同步（自动 `git pull` → CRDT 无损合并各设备记录 → 自动备份 `.bak` 写回本机 `ForeverTale.lua` → `git push`）：
  ```bash
  ./scripts/sync_multi_pc.sh
  # Windows / custom path:
  # cd backend && uv run python -m azeroth_chronicle.merger --repo ~/.forevertale-sync --git
  ```
- **AI 史官（MCP）**：将 `azeroth-mcp` 指向 `backend/.venv/bin/azeroth-mcp`（环境变量 `AZEROTH_CHRONICLE_DB` 指向 `~/.azeroth-chronicle/chronicle.db`）。
</details>

---

## License

Released under the [MIT License](LICENSE) © 2026 **Tigerio**.
