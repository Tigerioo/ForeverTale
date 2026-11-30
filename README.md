# 无限物语（ForeverTale · 艾泽拉斯旅行日志）

[![Release](https://img.shields.io/github/v/release/Tigerioo/azeroth-chronicle?color=C89B3C)](https://github.com/Tigerioo/azeroth-chronicle/releases)

**魔兽世界无限服（WoW Classic: Forever `1.60.1`）个人旅行日志与全维度冒险统计插件**——在后台零卡顿、静默记录你在艾泽拉斯走过的每一步，把漫长旅途沉淀成一份只属于自己的编年史手账。

- **行纪总览**：自动提炼你的专属冒险画像，一屏汇总游玩时长、野外足迹、航旅、任务征战、财富与旅途高光随笔
- **足迹与航旅**：每级升级耗时柱状图与明细、自动排除主城并按大地图归并的野外足迹排行、狮鹫/双足飞龙航次与常飞航线
- **宿敌与战友**：记住杀过你最多次的宿敌与复仇记录、并肩同行最久的黄金战友、狩猎统计与近期阵亡回顾
- **财富账本**：金币收支分类占比、各等级资产走势与单笔大额开销记录
- **兵器谱（装备编年史）**：直连原生衣柜统计全服武器/护甲收集率（如单手剑 `? / 86`）、静默记录陪你最久的“传家宝”寿命与 1–60 级换装进化史
- **传承档案与战网家族**：保留完整的传承进度查询、顺路探索提醒、一键钉选到屏幕小卡片，以及多角色跨号家族汇总
- **旅行手账卡片**：一键隐藏按钮纯净截图，把足迹、宿敌、战友与最新随笔浓缩成暗金手账发群 / NGA / 小红书

---

## 快速安装（30 秒上手）

1. 前往 [Releases](https://github.com/Tigerioo/azeroth-chronicle/releases) 下载最新版 **`ForeverTale-0.9.0.zip`**。
2. 解压得到 `ForeverTale` 文件夹，放入 `World of Warcraft/_forever_/Interface/AddOns/`。
3. 重启魔兽世界无限服客户端，在插件列表勾选 **「无限物语 · 艾泽拉斯旅行日志」**。
4. 游戏内点击屏幕小卡片，或输入 **`/ft`**（兼容旧命令 `/ac`）打开旅行日志主面板。

> **老用户平滑迁移**：若此前使用过旧版 `AzerothChronicle`，可运行 `scripts/migrate_savedvars.sh "<你的WoW目录>" "_forever_"` 将旧存档无损复制迁移至 `ForeverTale.lua`（原旧存档完整保留不删除）。

---

## 常用斜杠命令

| 命令 | 说明 |
| :--- | :--- |
| `/ft`（或 `/ac`） | 打开 / 关闭无限物语旅行日志主面板 |
| `/ft poster` | 打开旅行手账卡片（一键纯净截图留念） |
| `/ft note [文字]` | 随手写一句此刻的旅途随笔 |
| `/ft export` | 打开可复制的 Markdown 旅行日志摘要 |
| `/ft journey` / `nemesis` / `gold` / `armory` / `legacy` | 直达足迹航旅 / 宿敌战友 / 财富账本 / 兵器谱 / 传承档案 |
| `/ft hud [on\|off\|lock\|fade]` | 开关屏幕小卡片、锁定位置或开关战斗淡出 |
| `/ft config` | 打开游戏内设置页（`ESC → 选项 → 插件 → 无限物语`） |

---

<details>
<summary>进阶玩法（可选）：本地 Web 旅行报告 & AI 史官（MCP）</summary>

普通玩家仅安装游戏内插件即可享受完整功能。若希望在浏览器中查看高清图表、一键导出完整 Markdown 游记与 PNG 纪念长图，或用 AI 客户端自然语言回顾自己的冒险史，可启动可选的本机伴侣服务（100% 本机运行，绝不上传云端）：

```bash
cd backend
uv sync --extra dev
uv run azeroth-web --port 8765
```

打开 `http://127.0.0.1:8765` 点击 **「同步游戏存档」** 即可导入本机 `ForeverTale.lua`（同时兼容旧版 `AzerothChronicle.lua`），并支持一键导出 **Excel 明细 (.xlsx)**、**旅行游记 (MD)** 与 **纪念海报 (PNG)**。

也可以随时在终端一键同步最新游戏存档并生成 11 工作表 Excel 明细到 `exports/`：

```bash
./scripts/export_excel.sh
```

### 多台电脑无损同步（私有 Git 仓库方案）

如果你在多台电脑（Mac / Windows）上交替游玩，可以通过一个免费 GitHub **私有仓库**实现零冲突双向无损合并（按设备独立存放 `snapshots/<设备名>.lua`，绝不整文件互相覆盖）：

1. 在 GitHub 新建一个私有仓库（如 `forevertale-sync-private`），在每台电脑 clone 到 `~/.forevertale-sync`。
2. 退出魔兽客户端后运行一键同步（自动 `git pull` → 无损合并所有设备记录 → 自动备份 `.bak` 并写回本机 `ForeverTale.lua` → 更新本地 SQLite → `git push`）：

```bash
./scripts/sync_multi_pc.sh
# Windows 或自定义目录可直接运行：
# cd backend && uv run python -m azeroth_chronicle.merger --repo ~/.forevertale-sync --git
```

如需接入 AI 史官（MCP），在客户端配置中将 `azeroth-mcp` 指向 `backend/.venv/bin/azeroth-mcp`（环境变量 `AZEROTH_CHRONICLE_DB` 指向 `~/.azeroth-chronicle/chronicle.db`）。
</details>
