# 无限服传承助手（Azeroth Chronicle · 艾泽拉斯行纪）

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

**魔兽世界无限服（WoW Classic: Forever `1.60.1`）传承助手**——登录就告诉你**「还差哪个传承、去哪里点亮」**。

- **当前地图探索进度**，屏幕小卡片实时显示
- **「适合现在」智能排序**，按你所在地图、相邻地图与当前等级筛选最容易顺路完成的传承
- **搜索任何传承或地名**（如搜「灯塔」立刻查到《探索西部荒野》），一眼看清还缺哪几处子项
- **一键钉选到屏幕**，边练级边追进度，不用反复开面板
- **达成时弹出荣耀横幅**，一键生成高清战报卡片纯净截图发群 / NGA / 小红书
- **小号进度自动汇总**（有 2 个及以上角色时自动出现「战网家族」页签）

---

## 快速安装（30 秒上手）

1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载最新版 **`AzerothChronicle-0.7.0.zip`**。
2. 解压得到 `AzerothChronicle` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 登录魔兽世界无限服，勾选 **「无限服传承助手 · 艾泽拉斯行纪」**。
4. 游戏内直接点击屏幕小卡片，或输入 **`/ac`** 打开传承图鉴（首次打开自带 3 步新手引导）。

---

## 常用斜杠命令

| 命令 | 说明 |
| :--- | :--- |
| `/ac` | 打开 / 关闭传承图鉴 |
| `/ac poster` | 打开传承战报卡片（一键纯净截图分享） |
| `/ac config` | 打开游戏内设置页（`ESC → 选项 → 插件 → 无限服传承助手`） |
| `/ac hud [on\|off\|lock\|fade]` | 显示/隐藏屏幕小卡片、锁定位置或开关战斗淡出 |
| `/ac note [文字]` | 随手记一句此刻的心情 |

---

<details>
<summary>进阶极客模式（可选）：接入本地 AI 史官 MCP Server</summary>

普通玩家仅需安装上方游戏内插件包即可使用全部功能。如果你希望用 Claude / Antigravity / Cursor 等 AI 客户端自然语言查询你的冒险数据，可按如下步骤启动可选的本机伴侣后端：

```bash
cd backend
uv sync --extra dev
uv run azeroth-sync --watch &
```

在 MCP 客户端配置中添加 `azeroth-mcp` 指向 `backend/.venv/bin/azeroth-mcp`（环境变量 `AZEROTH_CHRONICLE_DB` 指向 `~/.azeroth-chronicle/chronicle.db`）即可使用 10 个只读分析工具。
</details>
