# 艾泽拉斯行纪（Azeroth Chronicle）

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

面向 **魔兽世界无限服（WoW Classic: Forever 1.60.1）** 的本地优先个人成长伴侣与冒险史官——集 **游戏内零卡顿采集与伴侣 HUD**、**三级战斗安全仪式提醒**、**本地暗金 Web 伴侣看板（含高清战报海报导出）** 与 **标准 AI 史官 MCP Server** 于一体。

---

## 核心特性（v0.3.0）

- **零 `CLEU` 工业级性能架构**：8 模块清晰分层（`Core` / `Insights` / `Tracker` / `Alerts` / `HUD` / `UI` / `Settings` / `Commands`），彻底移除高频战斗日志监听，团本/副本 **0 战斗帧率损耗**；内置 `/ac perf` 实时内存自检与 `/ac prune` 存档瘦身。
- **像素级暗金主面板（5 视图）**：发光金色 0–100% 经验圆环、`总览` / `升级记录` / `地图足迹` / `宿敌画像` / `本次冒险`，支持一键导出 Markdown 复盘与 `/ac note` 成长随笔。
- **方案 B · 迷你圆环伴侣块 HUD**：小地图下方常驻 `262×92` 迷你发光圆环卡片，实时显示当前地图有效停留（自动剔除 AFK 挂机）、本级耗时、近 15 分钟滑动 `XP/h` 预计升级倒计时（ETA）、任务/击杀/金币，支持战斗自动淡出与位置锁定。
- **三级战斗安全伴侣仪式体系**：
  - **Tier 1 · 升级 & 首领首杀仪式确认框**：战斗中自动暂存队列，**脱战 1.5s 后**居中弹出（整十级史诗金光边框），含上一级真实数据切片、历史节奏洞察、选填心情输入框与一键留影截图。
  - **Tier 2 · 重要事件横幅**：宿敌复仇、财富破 `10g/100g/1000g`、装备品质跃迁（首件蓝/紫装）、累计任务破 50/100/200，8 秒倒计时支持悬停暂停。
  - **Tier 3 · 轻量微气泡**：贴合伴侣块上方浮现 90% 升级冲刺、首次踏足新地图与战斗暂存回执。
- **暴雪原生插件设置页**：直接接入 `ESC → 选项 → 插件 → 艾泽拉斯行纪`（或 `/ac config`），全可视化开关与一键预览，零学习门槛。
- **三位一体本地闭环**：纯 Python 无 `eval` 解析 `SavedVariables` → 本机 SQLite → 本地 Web 看板（含 **1080×1440 高清 PNG 成长海报导出**）+ **8 工具标准 MCP Server** 接入任意 AI Agent。

---

## 快速安装

### 方式一：下载 GitHub Release 插件包（仅使用游戏内插件）
1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载 `AzerothChronicle-0.3.0.zip`。
2. 解压得到 `AzerothChronicle` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 进入魔兽世界无限服，勾选 **「艾泽拉斯行纪 (Azeroth Chronicle)」** 即可。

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

浏览器打开 **http://127.0.0.1:18765** 即可浏览你的艾泽拉斯成长档案并一键导出高清纪念海报。

---

## 游戏内常用命令

| 命令 | 说明 |
| :--- | :--- |
| `/ac` | 打开 / 关闭艾泽拉斯行纪主面板 |
| `/ac config` | 打开暴雪原生设置页（`ESC → 选项 → 插件`） |
| `/ac hud [on\|off\|lock\|fade]` | 开关迷你圆环伴侣块 / 锁定位置 / 开关战斗淡出 |
| `/ac alert [ceremony\|banner\|pill\|sound]` | 独立开关三级伴侣提醒与提示音 |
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
