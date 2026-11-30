# ForeverTale (无限物语) — Azeroth Travel Journal & Lifetime Stats

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-C89B3C.svg)](LICENSE)
[![WoW Forever](https://img.shields.io/badge/WoW%20Forever-1.60.1-3B82F6.svg)](#)
[![Locales](https://img.shields.io/badge/Locales-enUS%20%7C%20zhCN%20%7C%20zhTW-10B981.svg)](#)

**Author**: **Tigerio**

**ForeverTale (无限物语)** is a lightweight, zero-taint **personal travel journal & lifetime adventure chronicle** crafted for **World of Warcraft Classic: Forever (`1.60.1`)**. It passively records your leveling splits, wilderness zone footprints, gryphon/wind rider flights, nemesis & revenge stories, golden companions, gold ledger, weapon/armor wardrobe & heirloom longevity, Battle.net career profile, and Heritage progress — turning your journey into a museum-grade keepsake journal and shareable **Travel Postcard**.

> **Zero Combat Overhead**: No `COMBAT_LOG_EVENT_UNFILTERED`, no idle `OnUpdate` loops, no protected API hooks, zero taint. Fully localized in **English (`enUS`)** and **Chinese (`zhCN` / `zhTW`)** with live `/ft lang [auto|zh|en]` switching.

---

## English Overview

### Key Features
- **Overview (`总览`)**: Personal adventurer archetype, total playtime (AFK excluded), wilderness footprints, flights, lifetime quests, gold, and your timeline of highlights & personal journal notes.
- **Zones & Flights (`足迹与航旅`)**: Per-level time bar chart & split breakdown, capital-excluded wilderness zone rankings (indoor subzones auto-merged), and Flight Master route archive.
- **Nemesis & Allies (`宿敌与战友`)**: Tracks the foes who defeated you most (and whether you avenged yourself), your longest-running party companions, top hunted creatures, and recent death log.
- **Gold Ledger (`财富账本`)**: Income/expense category breakdown, gold trend by level, and top 8 largest single expenses.
- **Armory & Collections (`兵器谱`)**: Live native Wardrobe appearance progress (`C_TransmogCollection`), Mounts / Battle Pets / Toys collections, **Heirloom Longevity** (hours worn, level span, kills accompanied), and Lv.1–60 Gear Upgrade Timeline.
- **Career Profile (`生涯档案`)**: Reads Battle.net server-persisted data — lifetime completed quests, full Azeroth faction reputations, primary & secondary professions + learned recipe counts, PvP lifetime honorable kills & rank, and native statistics.
- **Heritage & Roster (`传承档案` / `战网家族`)**: Smart nearby exploration radar, one-click pin to Companion HUD, and cross-character account overview.
- **Travel Postcard (`★ Postcard`)**: One-click Clean Screenshot mode that hides action bars/windows briefly and captures a double-gold-bordered keepsake card straight to `Screenshots/`.

### Quick Install
1. Download **`ForeverTale-1.0.0.zip`** from [GitHub Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) (or via CurseForge / Wago / AddOn Managers).
2. Extract the `ForeverTale` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Restart WoW Forever and enable **ForeverTale**.
4. Click the mini Companion HUD card or type **`/ft`** in chat (Switch UI language anytime with `/ft lang en` or `/ft lang zh`).

### Slash Commands
| Command | Description |
| :--- | :--- |
| `/ft` (or `/ac`) | Toggle ForeverTale Travel Journal |
| `/ft poster` | Open the shareable Travel Postcard (with Clean Screenshot) |
| `/ft note [text]` | Jot down a personal journal note |
| `/ft export` | Export a copy-ready Markdown travel recap |
| `/ft lang [auto\|zh\|en]` | Switch UI language (`auto`, `zh`, or `en`) |
| `/ft journey` / `nemesis` / `gold` / `armory` / `profile` / `legacy` | Jump directly to any chapter |
| `/ft hud [on\|off\|lock\|fade]` | Toggle Companion HUD, lock position, or toggle combat fade |
| `/ft config` / `stats` / `prune` | Open Blizzard settings / quick chat stats / prune old raw logs |

---

## 中文介绍（无限物语 · 艾泽拉斯旅行日志）

**魔兽世界无限服（WoW Classic: Forever `1.60.1`）个人旅行日志与全维度冒险统计插件**——在后台零卡顿、静默记录你在艾泽拉斯走过的每一步，把漫长旅途沉淀成一份只属于自己的编年史手账。

### 核心功能
- **总览**：自动提炼你的专属冒险画像，一屏汇总游玩时长、野外足迹、航旅、历史任务与征战、财富与旅途高光随笔
- **足迹与航旅**：每级升级耗时柱状图与明细、自动排除主城并按大地图归并的野外足迹排行、狮鹫/双足飞龙航次与常飞航线
- **宿敌与战友**：记住杀过你最多次的宿敌与复仇记录、并肩同行最久的黄金战友、狩猎统计与近期阵亡回顾
- **财富账本**：金币收支分类占比、各等级资产走势与单笔大额开销记录
- **兵器谱（装备与藏品）**：直连原生衣柜统计全服武器/护甲收集率、坐骑/宠物/玩具收藏、静默记录陪你最久的“传家宝”寿命与 1–60 级换装进化史
- **生涯档案（战网服务器数据）**：直连历史已完成任务总库、全艾泽拉斯声望人脉谱、主副专业技能与配方数、荣誉击杀与军衔、官方生涯统计
- **传承档案与战网家族**：保留完整的传承进度查询、顺路探索提醒、一键钉选到屏幕小卡片，以及多角色跨号家族汇总
- **旅行手账卡片**：一键隐藏按钮纯净截图，把足迹、宿敌、战友与最新随笔浓缩成暗金手账发群 / NGA / 小红书
- **双语支持（中 / 英）**：自动识别客户端语言，也支持游戏内输入 `/ft lang en` / `/ft lang zh` 一键切换

### 快速安装（30 秒上手）
1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载最新版 **`ForeverTale-1.0.0.zip`**。
2. 解压得到 `ForeverTale` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 重启魔兽世界无限服客户端，在插件列表勾选 **「无限物语 · 艾泽拉斯旅行日志」**。
4. 游戏内点击屏幕小卡片，或输入 **`/ft`**（兼容旧命令 `/ac`）打开旅行日志主面板。

> **老用户平滑迁移**：若此前使用过旧版 `AzerothChronicle`，可运行 `scripts/migrate_savedvars.sh "<你的WoW目录>" "_forever_"` 将旧存档无损复制迁移至 `ForeverTale.lua`（原旧存档完整保留不删除）。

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
