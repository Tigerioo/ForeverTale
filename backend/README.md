# ForeverTale Companion Backend (`azeroth-chronicle`)

Local-first Python companion toolchain for **ForeverTale** (WoW Classic: Forever `1.60.1` / Classic Era `1.15.8`):

- **SavedVariables Lua Parser** (`azeroth_chronicle.lua_parser`)
- **Multi-PC CRDT Lossless Merger & Private Git Sync** (`forevertale-sync` / `azeroth_chronicle.merger`)
- **SQLite Sync & Multi-Dimensional Analytics** (`azeroth-sync` / `azeroth_chronicle.analytics`)
- **Local FastAPI Web Dashboard** (`azeroth-web` / `azeroth_chronicle.web_app`)
- **Styled Multi-Sheet Excel Export** (`forevertale-excel` / `azeroth_chronicle.excel_export`)
- **MCP Server ("AI Chronicler")** (`azeroth-mcp` / `azeroth_chronicle.mcp_server`)

## Quick Start

```bash
uv sync --extra dev
uv run pytest
uv run azeroth-web --port 8765
```

## 本地阅读器

在仓库的 `backend/` 目录执行上方命令，需要 Python 3.11 或更新版本和 `uv`。启动后打开 [本机阅读器](http://127.0.0.1:8765/)。默认数据库为 `~/.azeroth-chronicle/chronicle.db`。服务没有登录验证，请保留默认的本机监听地址 `127.0.0.1`。

- **先看效果**　在空白页或「阅读偏好」中选择「翻阅演示手账」。演示查询和导出使用独立的临时 SQLite 库，其他标签页仍可查看真实记录。点击「退出演示」返回本机库，服务退出时清理临时库。
- **导入自己的旅程**　在游戏内执行 `/reload` 或退出游戏，点击「选择存档」或「同步存档」。核对游戏版本、账号尾号和文件名，勾选本次需要的文件。多份文件默认都不勾选。每份存档单独显示导入结果，网页同步不会改写游戏文件。
- **查找和定制**　「旅途手记 → 查看全部」可搜索标题和地图、只看随笔。「升级编年史」可选择起止等级。聚焦柱状图后可用方向键查看各级数据。「阅读偏好」可以切换暮夜蓝、暖纸白或跟随系统，调整字号、隐藏总览区块、关闭角色记忆。这些偏好保存在当前浏览器。

网页演示与写入示例的命令用途不同。`azeroth-sync --seed-demo` 会将演示角色写进指定数据库。`azeroth-web --seed-demo-if-empty` 和兼容接口 `POST /api/seed-demo` 只对空库写入。需要持久化示例时，建议用 `--db` 单独指定测试库。

## 导入存档与核对来源

网页未找到存档时，可手动指定账号级文件。将下例路径替换为实际安装路径和账号目录。旧版文件 `AzerothChronicle.lua` 也可导入。

```bash
save="/Applications/World of Warcraft/_forever_/WTF/Account/账号目录/SavedVariables/ForeverTale.lua"
db="$HOME/.azeroth-chronicle/account-a.db"
uv run azeroth-sync --lua "$save" --db "$db"
uv run azeroth-web --db "$db" --port 8765
```

需要持续导入时，在另一个终端重新设置上例的 `save` 和 `db` 变量，再运行 `uv run azeroth-sync --lua "$save" --db "$db" --watch`。监听器会检查文件是否已稳定写完，支持重命名替换。刷新阅读器查看更新，按 `Ctrl+C` 停止监听。省略 `--lua` 会尝试导入自动发现的全部账号。要让不同账号的资料独立存放，为每个账号指定不同的 `--db`，并让导入、阅读器和导出使用相同的数据库路径。

在页面顶部打开「数据来源」，可核对角色、插件和存档格式版本、文件 SHA-256 摘要，以及三项生涯统计的取值依据。

| 信息 | 如何解读 |
| --- | --- |
| 最近记录 | 从角色事件、快照等时间戳中取最新值。缺少时间戳时显示未记录。 |
| 入库时间 | 该角色最近一次导入 SQLite 的时间。再次导入同一文件也可能更新此时间。 |
| 文件摘要 | 用于比对两份文件的内容，无法证明游戏记录是否齐全。 |
| 任务、击杀、阵亡 | 每项独立优先采用官方快照，缺失时依次采用本地累计、保留明细。三个数字不相加，官方明确返回的 0 也有效。核验时间只对应官方统计。 |

金币保留到铜币，1 铜等于 0.0001 金。分类收支包含历史汇总。记录条数按插件合并后的流水计算，缺少历史条数时显示横线。各等级最高余额和最高日净额只依据保留明细，日期按 UTC 划分。

详细列表只包含保留下来的事件。中途安装、清理旧记录或使用旧版存档，都可能导致明细与总数不同。若出现同名角色，请在网页按服务器选择，命令行使用完整角色 GUID。可从本机 [角色列表](http://127.0.0.1:8765/api/characters) 查看 `char_guid`，避免公开该列表。

解析器只读取 Lua 数据，不执行存档脚本。导入时会检查根表、版本、角色标识和记录结构。发现文件损坏、角色记录倒退、身份冲突或读取期间文件发生变化时，会拒绝本次文件或回滚该文件的修改。请先核对账号和版本，等待游戏保存完成后重试。网页批量导入中已经成功的其他文件会保留。

## 多台电脑与多个账号

多机合并使用 `forevertale-sync --lua-path`。发现多份候选存档时，命令会停止并要求明确选择。每次只指定一份账号存档，**不同账号使用独立的同步目录和数据库**。下例沿用前面的 `save`、`db` 变量。每台电脑请使用不同的 `--device` 名称，以免替换另一台设备的快照。

```bash
uv run forevertale-sync --lua-path "$save" --db "$db" \
  --repo "$HOME/.forevertale-sync/account-a" --device mac-mini --no-write-back
```

`--no-write-back` 只跳过游戏目录写回，仍会更新同步目录的设备快照、合并总档及 SQLite。先在阅读器核对数据。需要写回时，退出游戏后再运行相同命令并去掉 `--no-write-back`。无法确认游戏已退出或发现源文件发生变化时，默认会跳过写回，请查看终端提示。

写回前会在原文件旁保留 `.lua.bak`，并在同步目录的 `backups/设备名/` 留下滚动备份，每台设备默认保留 20 份，可用 `--max-backups` 调整。选择 `--git` 会从配置的仓库拉取数据，并在有变更时提交、推送设备快照与合并总档。这些文件可能包含个人随笔和其他玩家信息，请先核对私有仓库及访问权限。

## 导出与隐私

「导出」支持 Excel 明细、Markdown 游记和 PNG 海报。分享前可勾选「海报隐藏姓名、服务器和手记」，隐藏角色、服务器、战友和宿敌名称及手记标题，同时替换文件名中的角色名。该选项仅作用于 PNG，Excel 和 Markdown 仍可能包含个人资料。海报也会保留等级、职业和统计信息。

要从指定数据库导出工作簿，可使用下例并替换角色 GUID。`--no-sync` 会跳过导出前的自动扫描和导入。

```bash
uv run forevertale-excel --db "$db" --no-sync --character "Player-实际角色GUID" --output ./exports/
```

「AI 史官」提供 MCP 客户端配置示例。请将可执行文件和 `FOREVERTALE_DB` 换为本机绝对路径。MCP 使用自己配置的数据库，网页进入演示模式不会改变它的读取范围。连接 AI 客户端前请检查其隐私设置，查询内容可能被发送给模型服务商。

## 回归检查

在 `backend/` 目录运行。安装 Lua 5.1 或 LuaJIT 可额外运行插件回放与阅读器之间的存档联调。第一组检查覆盖存档解析、导入回滚、来源选择、多机合并、导出和接口。

```bash
uv sync --extra dev
uv run --no-sync python -m pytest -q
```

可选的浏览器检查需要 Node.js、npm 和 Chromium。以下命令将 Playwright 安装到临时目录。测试自行启动本机临时服务，用生成的样本检查演示隔离、四种屏宽下的九个章节、角色切换、错误重试、阅读偏好及三种导出。

```bash
pw_dir="$(mktemp -d)"
npm install --prefix "$pw_dir" --no-save --no-package-lock playwright
export PLAYWRIGHT_BROWSERS_PATH="$pw_dir/browsers"
"$pw_dir/node_modules/.bin/playwright" install chromium --only-shell
NODE_PATH="$pw_dir/node_modules" uv run --no-sync node --test tests/reader.browser.cjs
```
