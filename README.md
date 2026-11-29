# 艾泽拉斯行纪（Azeroth Chronicle）· 成长伴侣 & 传承助手

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

面向 **魔兽世界无限服（WoW Classic: Forever 1.60.1）** 的开箱即用 **游戏内全功能暗金伴侣工作台 & 传承助手**——无需安装任何外部环境，解压放进 `AddOns/` 即可在魔兽内直接享有 **900×560 左侧边栏工作台**、**战网跨角色切换**、**无限服传承家族谱 & 顺路探索雷达**、**纯 Lua 原生图表**、**财富账本与航旅宿敌全览**、**三级战斗安全仪式提醒** 以及 **史诗战报一键纯净留影**（同时可选配本机 SQLite + 10 工具 AI 史官 MCP 进阶模式）。

---

## 核心特性（v0.5.0）

- **开箱即用 · 900×560 游戏内暗金工作台（7 大完整视图，无需 Web/Python）**：
  - **战网角色无缝切换**：侧边栏一键切换同战网下任意角色（含小号）的完整成长档案。
  - **◆ 冒险总览**：专属冒险画像与特征标签、发光 0–100% 经验圆环、6 大 KPI 指标、原生升级耗时柱状图、高光里程碑与地图足迹 TOP 4。
  - **★ 传承家族谱（无限服独有）**：直接聚合战网下全角色贡献榜，内置 `全部 / 冲刺 >=50% / 区域探索 / 已达成` 筛选器、当前地图顺路探索雷达（悬停看缺漏子区）与全账号传承点亮时间轴。
  - **▲ 升级编年史**：支持 `Lv.1-20 / 21-40 / 41-60 / 全部` 切片、纯 Lua 原生悬停柱状图与可滚轮升级明细表。
  - **◎ 地图与航旅**：狮鹫/双足飞龙起降航次、飞行总耗时、航旅开销与最常航线排行 + 全地图有效停留排行（自动剔除 AFK 挂机并规范化室内区域归属）。
  - **⚔ 宿敌与战友**：最大宿敌危险条与 `已复仇 / 待雪耻` 实时追踪、近期阵亡档案、黄金搭档同队榜与猎杀 TOP 10。
  - **◈ 财富账本**：收支来源水平柱状图（任务/拾取/售卖/修理/飞行/训练/拍卖）、最富有一日、最大单笔开销 TOP 8 与随等级净资产柱状图。
  - **✦ 随笔与设置**：内置快捷随笔输入框（无需手打 `/ac note`）、里程碑分类筛选、一键 Markdown 导出与性能/瘦身维护。
- **游戏内「史诗战报留影卡片」（`Poster.lua` / `/ac poster`）**：双金边博物馆级战报弹框，汇聚发光圆环、6 大高光指标、最深足迹、代表传承与随笔；点击 **「纯净一键截图留影」** 自动隐去按钮并调用原生安全接口 `Screenshot()`，直出分享图发群/发帖。
- **方案 B · 迷你圆环伴侣块 HUD + 三级战斗安全仪式体系**：
  - 小地图旁常驻 `262×92` 迷你发光圆环卡片，实时联动当前地图探索进度（如 `赤脊山 · 探索 9/11`）与近 15 分钟滑动 `XP/h` 升级 ETA。
  - **Tier 1** 升级 & 首领首杀仪式确认框（战斗中自动暂存、脱战 1.5s 弹出）；**Tier 2** 传承达成 / 宿敌复仇 / 财富与装备突破横幅；**Tier 3** 顺路探索收尾雷达（≥75% 仅剩 1–3 子区）与 90% 冲刺微气泡。
- **零 `CLEU` 工业级性能架构**：12 模块清晰分层（`Core` / `Analytics` / `Charts` / `Insights` / `Heritage` / `Tracker` / `Alerts` / `HUD` / `UI` / `Poster` / `Settings` / `Commands`），**惰性构建 UI**、**零全局覆盖**、**零保护 API 调用**、**0 战斗帧率损耗**。

---

## 快速安装

### 方式一：普通玩家推荐（仅下载游戏内插件包，开箱即用 100% 功能）
1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载 **`AzerothChronicle-0.5.0.zip`**。
2. 解压得到 `AzerothChronicle` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 进入魔兽世界无限服，勾选 **「艾泽拉斯行纪 · 成长伴侣 & 传承助手」** 即可（从旧版本升级至 `v0.5.0` 需**完整重启一次魔兽客户端**以加载新增模块）。
4. 游戏内输入 **`/ac`** 打开暗金工作台，或 **`/ac poster`** 生成史诗战报卡片！

### 方式二：进阶极客模式（可选，接入 AI 史官 MCP Server & 本机 SQLite）

```bash
# 1. 源码软链接安装插件
chmod +x scripts/install_addon.sh
./scripts/install_addon.sh "/Volumes/你的硬盘/Games/World of Warcraft" "_forever_"

# 2. 安装可选 Python 后端（同步 SavedVariables -> SQLite + AI 史官 MCP）
cd backend
uv sync --extra dev
uv run azeroth-sync --watch &
```

---

## 游戏内常用命令

| 命令 | 说明 |
| :--- | :--- |
| `/ac` | 打开 / 关闭 900×560 艾泽拉斯行纪暗金工作台 |
| `/ac legacy` | 直达工作台 **「★ 传承家族谱」** 视图 |
| `/ac poster` | 打开 **「史诗战报留影卡片」**（一键纯净截图分享） |
| `/ac config` | 打开暴雪原生设置页（`ESC → 选项 → 插件`） |
| `/ac hud [on\|off\|lock\|fade]` | 开关迷你圆环伴侣块 / 锁定位置 / 开关战斗淡出 |
| `/ac alert [ceremony\|banner\|pill\|explore\|sound]` | 独立开关三级伴侣提醒、顺路探索雷达与提示音 |
| `/ac test [levelup\|boss\|banner\|pill]` | 一键预览升级仪式框、首杀框、横幅与微气泡 |
| `/ac note [文字]` | 记录绑定当前等级与地图的成长随笔 |
| `/ac perf` / `/ac prune` | 实时性能内存自检 / SavedVariables 历史流水瘦身 |

---

## 接入 AI 史官（MCP Server）

在你的 MCP 客户端（Antigravity / Claude Desktop / Cursor 等）配置中加入：

```json
{
  "mcpServers": {
    "azeroth-chronicle": {
      "command": "/path/to/azeroth-chronicle/backend/.venv/bin/azeroth-mcp",
      "args": [],
      "env": {
        "AZEROTH_CHRONICLE_DB": "/path/to/home/.azeroth-chronicle/chronicle.db"
      }
    }
  }
}
```

内置 10 个只读分析工具：`list_characters`、`get_character_overview`、`get_level_journey`、`get_zone_footprint`、`get_nemesis_and_kills`、`get_gold_analytics`、`get_milestones`、`get_flight_stats`、`get_legacy_progress`、`query_chronicle_sql`。
