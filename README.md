# 艾泽拉斯行纪（Azeroth Chronicle）· 成长伴侣 & 传承助手

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

面向 **魔兽世界无限服（WoW Classic: Forever 1.60.1）** 的本地优先个人成长伴侣、**传承助手（Legacy Challenges Companion）**与冒险史官——集 **游戏内零卡顿采集与伴侣 HUD**、**无限服专属顺路探索雷达**、**三级战斗安全仪式提醒**、**本地暗金 Web 看板（含战网传承家族谱 & 高清海报导出）** 与 **10 工具标准 AI 史官 MCP Server** 于一体。

---

## 核心特性（v0.4.0）

- **无限服专属 · 传承印记 & 顺路探索雷达（`Heritage.lua`）**：
  - **惰性一次扫描 + 2s 防抖**：彻底告别心跳轮询，零战斗帧率损耗；自动识别无限服 **传承挑战（Legacy Challenges）** 进度与当前所在地图的探索子项。
  - **顺路探索雷达**：迷你圆环伴侣块实时显示当前地图探索进度（如 `赤脊山 · 探索 9/11`）；当进度达到 **≥75% 且仅剩 1–3 个探索子区** 时，通过 Tier 3 微气泡轻声提示“顺路收尾”，无需打开大地图来回比对。
  - **传承达成荣耀仪式**：达成任意传承挑战时自动弹出 Tier 2 荣誉横幅，并持久化记录达成时的角色等级、地图坐标与时间戳。
- **零 `CLEU` 工业级性能架构**：9 模块清晰分层（`Core` / `Insights` / `Heritage` / `Tracker` / `Alerts` / `HUD` / `UI` / `Settings` / `Commands`），零全局覆盖、零保护 API 调用、零高频战斗日志监听，团本/副本 **0 战斗帧率损耗**；内置 `/ac perf` 实时内存自检与 `/ac prune` 存档瘦身。
- **像素级暗金主面板（6 视图）**：发光金色 0–100% 经验圆环，`总览` / `升级记录` / `地图足迹` / `宿敌画像` / `本次冒险` / **`传承印记`**，支持一键导出 Markdown 复盘、`/ac note` 成长随笔与飞行航线统计。
- **方案 B · 迷你圆环伴侣块 HUD**：小地图下方常驻 `262×92` 迷你发光圆环卡片，实时显示当前地图（自动规范化室内区域归属）与探索进度、有效停留（剔除 AFK 挂机）、本级耗时、近 15 分钟滑动 `XP/h` 预计升级倒计时（ETA）、任务/击杀/金币/飞行统计，支持战斗自动淡出与位置锁定。
- **三级战斗安全伴侣仪式体系**：
  - **Tier 1 · 升级 & 首领首杀仪式确认框**：战斗中自动暂存队列，**脱战 1.5s 后**居中弹出（整十级史诗金光边框），含上一级真实数据切片、历史节奏洞察、选填心情输入框与一键留影截图。
  - **Tier 2 · 重要事件横幅**：传承挑战达成、宿敌复仇、财富破 `10g/100g/1000g`、装备品质跃迁（首件蓝/紫装）、累计任务破 50/100/200，8 秒倒计时支持悬停暂停。
  - **Tier 3 · 轻量微气泡**：贴合伴侣块上方浮现 **顺路探索收尾雷达**、90% 升级冲刺、首次踏足新地图与战斗暂存回执。
- **暴雪原生插件设置页**：直接接入 `ESC → 选项 → 插件 → 艾泽拉斯行纪`（或 `/ac config`），全可视化开关（含顺路探索雷达开关）与一键预览，零学习门槛。
- **三位一体本地闭环**：纯 Python 无 `eval` 解析 `SavedVariables` → 本机 SQLite → 本地暗金 Web 看板（含 **战网跨角色传承家族谱**、飞行统计与 **1080×1440 高清 PNG 成长海报导出**）+ **10 工具标准 MCP Server**（含 `get_legacy_progress`、`get_flight_stats`）接入任意 AI Agent。

---

## 快速安装

### 方式一：下载 GitHub Release 插件包（仅使用游戏内插件）
1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载 `AzerothChronicle-0.4.0.zip`。
2. 解压得到 `AzerothChronicle` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 进入魔兽世界无限服，勾选 **「艾泽拉斯行纪 · 成长伴侣 & 传承助手」** 即可（首次从旧版本升级至 `v0.4.0` 需完整重启一次魔兽客户端以加载新增的 `Heritage.lua`）。

### 方式二：源码软链接安装（推荐，配合本机 Web 看板 & AI 史官）

```bash
# 1. 安装游戏内插件软链接（支持外置存储卡路径）
chmod +x scripts/install_addon.sh
./scripts/install_addon.sh "/Volumes/你的硬盘/Games/World of Warcraft" "_forever_"

# 2. 安装 Python 后端环境（Python 3.11+ / uv）
cd backend
uv sync --extra dev

# 3. 同步外置卡 / 本机存档并启动 Web 伴侣看板
uv run azeroth-sync --watch &
uv run azeroth-web --port 18765
```

浏览器打开 **http://127.0.0.1:18765** 即可浏览你的艾泽拉斯成长档案、战网传承家族谱并一键导出高清纪念海报。

---

## 游戏内常用命令

| 命令 | 说明 |
| :--- | :--- |
| `/ac` | 打开 / 关闭艾泽拉斯行纪主面板 |
| `/ac legacy` | 直达主面板 **「传承印记」** 页签（查看顺路探索与最接近完成的传承挑战） |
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
