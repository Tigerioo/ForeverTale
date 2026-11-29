# 艾泽拉斯行纪（Azeroth Chronicle）

面向 **魔兽世界无限服（WoW Classic: Forever 1.60.x）** 的本地优先个人成长伴侣：
- **游戏内插件（Lua）**：无感采集升级轨迹、每级耗时、地图停留（自动剔除 AFK 挂机）、任务历程、击杀与宿敌归因（针对 1.60 / 12.x 引擎 Secret Values 防御封装 + XP 聊天双源保底）、金币分类账本、黄金搭档与 `/ac note` 成长随笔，并内置 4-Tab 暗金风格伴侣面板。
- **本机同步守护进程 + SQLite**：安全解析 `SavedVariables/AzerothChronicle.lua`（零 `eval`），增量幂等入库 `~/.azeroth-chronicle/chronicle.db`，支持自动匹配升级截图。
- **本地 Web 伴侣看板**：浏览器打开即用，涵盖冒险总览、升级编年史切片、地图足迹、宿敌与复仇、财富账本、MCP 接入指引。
- **标准 AI 史官 MCP Server**：直接接入 Antigravity / Claude Desktop / Cursor，用自然语言回溯你的艾泽拉斯人生。

---

## 快速开始

### 1. 安装后端环境（Python 3.11+ / `uv`）

```bash
cd backend
uv sync --extra dev
```

### 2. 立即体验（加载 Lv.1–60 演示数据 + 启动本地 Web 看板）

```bash
cd backend
uv run azeroth-sync --seed-demo
uv run azeroth-web
```

浏览器打开 **http://127.0.0.1:8765** 即可浏览成长伴侣看板。

### 3. 安装游戏内插件到魔兽世界无限服

```bash
chmod +x scripts/install_addon.sh
./scripts/install_addon.sh "/Applications/World of Warcraft" "_forever_"
```

*(如果你的客户端安装在自定义路径，把第一个参数替换为你的 `World of Warcraft` 目录即可。)*

进入游戏后可用命令：
- `/ac`：打开/关闭游戏内伴侣面板
- `/ac note <一句话>`：记录绑定当前等级与地图的冒险随笔
- `/ac stats`：聊天框快速查看汇总
- `/ac screenshot`：开关升级/首杀自动截屏

### 4. 开启实时同步（下线 / `/reload` 自动入库）

```bash
cd backend
# 自动扫描 /Applications/World of Warcraft/_forever_/WTF/Account/*/SavedVariables/AzerothChronicle.lua
uv run azeroth-sync --watch

# 或手动指定路径
uv run azeroth-sync --lua "/path/to/AzerothChronicle.lua" --watch
```

### 5. 接入 AI 史官（MCP Server）

在你的 MCP 客户端（Antigravity / Claude Desktop / Cursor）配置中添加：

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
