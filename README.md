# 艾泽拉斯行纪（Azeroth Chronicle）· 成长伴侣 & 传承助手

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

面向 **魔兽世界无限服（WoW Classic: Forever 1.60.1）** 的开箱即用 **游戏内全功能暗金伴侣工作台 & 传承助手**——无需安装任何外部环境，解压放进 `AddOns/` 即可在魔兽内直接享有 **900×560 左侧边栏工作台**、**战网跨角色切换**、**无限服传承家族谱 & 顺路探索雷达**、**纯 Lua 原生图表**、**财富账本与航旅宿敌全览**、**三级战斗安全仪式提醒** 以及 **史诗战报一键纯净留影**（同时可选配本机 SQLite + 10 工具 AI 史官 MCP 进阶模式）。

---

## 核心特性（v0.6.0 · 传承核心重构）

- **全插件以「无限服传承挑战（Legacy Challenges）」为核心，开箱即用 `928×588` 暗金工作台（6 大视图，无需 Web/Python）**：
  - **传承总览（默认入口）**：专属无限服传承阶位（如 `传承启程者` / `艾泽拉斯守望者`）、发光传承/探索进度圆环、**各分类传承完成率原生柱状图**、当前地图顺路探索雷达、最易顺路点亮 TOP 3（点击直达详情）与近期点亮传承印记。
  - **传承图鉴（交互式百科 + HUD 焦点钉选）**：内置**实时关键词搜索框**（可直接搜传承名、分类甚至尚缺子区名如“灯塔”）、5 态筛选器（全部 / 冲刺 ≥50% / 区域探索 / 待完成 / 已达成），点击任意传承即可查看**完整尚缺/已点亮子项明细**，并一键 **「钉选至伴侣块 HUD」** 实时追踪！
  - **战网家族谱**：直接聚合 `AzerothChronicleDB` 同战网全角色贡献榜（点击小号无缝切换档案）与全账号传承点亮编年史（记录达成角色、等级、地点与时间）。
  - **成长编年史**：升级耗时原生悬停柱状图与 `Lv.1-20 / 21-40 / 41-60 / 全部` 切片明细表。
  - **足迹与航旅**：狮鹫/双足飞龙航旅统计 + 全地图有效停留排行（自动剔除 AFK，**每张地图直接联动显示 `[★ 已制霸]` / `[探索 13/14]` 徽章，点击直达传承图鉴**）。
  - **财富与随笔**：金币收支来源拆解、最富有一日、内置快捷传承随笔输入框、里程碑筛选与性能维护工具。
- **游戏内「传承战报留影卡片」（`Poster.lua` / `/ac poster`）**：双金边博物馆级战报弹框，突出展示传承总进度圆环、区域探索制霸、冲刺在望数、代表传承与个人随笔；点击 **「纯净一键截图留影」** 自动隐去按钮并调用原生安全接口 `Screenshot()` 直出分享图。
- **方案 B · 迷你圆环伴侣块 HUD + 三级战斗安全仪式体系**：
  - 小地图旁常驻 `262×92` 迷你圆环卡片，优先实时追踪你**钉选的传承焦点**（如 `★ 中级附魔 94/150`）或当前地图探索进度（如 `西部荒野 · 探索 13/14`）。
  - **Tier 1** 升级 & 首杀仪式框（脱战弹出）；**Tier 2** 传承达成荣耀横幅；**Tier 3** 顺路探索收尾雷达（≥75% 仅剩 1–3 子区）微气泡。
- **零 `CLEU` 工业级性能架构**：12 模块清晰分层、暴雪原生清晰图标（零缺字方框）、**惰性构建 UI**、**零全局覆盖**、**0 战斗帧率损耗**。

---

## 快速安装

### 方式一：普通玩家推荐（仅下载游戏内插件包，开箱即用 100% 功能）
1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载 **`AzerothChronicle-0.6.0.zip`**。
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
