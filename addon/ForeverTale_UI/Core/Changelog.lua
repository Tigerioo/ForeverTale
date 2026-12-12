-- ForeverTale: In-Game Changelog & "What's New" Update Popup
-- Displays a once-per-version dark-gold update popup after login (combat-safe, account-wide seen state)
-- and provides a scrollable multi-version history viewer accessible anytime via UI, Settings, or /ft changelog.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

AC.CHANGELOG = {
    {
        version = "1.7.2",
        date = "2026-12-12",
        titleZh = "资产峰值、收支核对与印章提醒",
        titleEn = "Peak balance, ledger checks and seal alerts",
        itemsZh = {
            "【金币】输入 /ft gold 查看生涯最高余额、累计收支与单笔之最。峰值等级和时间有对应记录时才会显示。",
            "【账本】修复重复扣款。可切换「仅明细」与「含归档」。旧归档可能重叠时，默认只统计保留的明细。",
            "【野外与装备】去除重复阵亡记录，补查旧版死亡回顾。残缺的等级快照按部位区分实拍和历史推算。",
            "【印章】点击提醒直接查看对应印章。错过提醒时，可在印章簿的「最近获得」中回看。",
        },
        itemsEn = {
            "Open /ft gold to compare your highest balance with total income, expenses and individual transactions. Peak dates and levels require a matching observation.",
            "Fixed duplicate charges. Switch between retained entries and totals including archives. The journal excludes suspect archives by default.",
            "Removed duplicate deaths and added a fallback for older death recaps. Partial outfits distinguish observed items from estimates in each slot.",
            "Click a seal alert to open the matching seal. Find missed alerts in the seal book under Recent seals.",
        },
    },
    {
        version = "1.7.1",
        date = "2026-12-12",
        titleZh = "等级装备快照、野外阵亡记录与数据来源",
        titleEn = "Level outfits, world deaths and data sources",
        itemsZh = {
            "【等级快照】每级保留最后一次可靠的全身装备记录。旧等级按穿戴范围和换装时间逐槽推算，问号代表缺少记录。输入 /ft snap 查看。",
            "【野外 PvP】在 /ft pvp 中切换击杀与阵亡。死亡回顾能确认对手时自动记入恩怨录，未确认的记录可以手动补记、修改和撤销。",
            "【数据来源】输入 /ft sources 核对官方统计、本地累计和读取时间。修复短途停留、升级、任务和收支统计中的漏记与重复计数。",
            "【手账设置】新增配色、缩放、减少动效和勿扰模式。可以选择冒险建议、预览公会分享内容，并管理卡片隐私。",
        },
        itemsEn = {
            "Time Mirror keeps the last reliable outfit at each level. Older sets use wear ranges and recorded swaps. A question mark indicates a missing record. Open /ft snap to browse.",
            "Switch between kills and deaths in /ft pvp. Death recaps can identify rivals. You can confirm, edit or undo an attribution when the opponent was unknown.",
            "Open /ft sources to compare server and local counts and check when they were read. Fixed counting errors for short visits, level transitions, quests and money.",
            "Choose a palette, scale, reduced motion, quiet mode and adventure suggestions. Preview guild messages and control postcard privacy.",
        },
    },
    {
        version = "1.7.0",
        date = "2026-12-09",
        titleZh = "四模块按需微内核、零黑框暗金引擎、Atlas 2.0、全局速搜 & PvP 交互甜甜圈饼图",
        titleEn = "4-Module LoD Micro-Kernel, Zero-Backdrop Obsidian Gold Engine, Atlas 2.0, Quick-Search & Interactive PvP Donut Charts",
        itemsZh = {
            "【微内核 + 四模块按需加载 & Schema v8 极致性能】主窗口全视图拆分为按需子插件 ForeverTale_UI（未开 /ft 时 0 KB 主界面内存），英文词库拆分为按需 ForeverTale_LocaleEN；上线 Schema v8 紧凑存档、脏纪元缓存（<1 KB 切页）、协程登录流水线、增量印章结算与 TGA 媒体深度压缩！",
            "【零黑框 GPU 材质引擎 & 统一暗金美学】全面升级零 Backdrop 渲染与圆形遮罩、3D 影棚光照并统一锁定 Obsidian Gold 暗金风格；修复悬停发光发白、装备槽边框污渍与试衣间悬停报错。",
            "【全局速搜（/ft find / Ctrl+K）、NextAction 智能大脑 & 大地图迷雾图钉】支持 1ms 内检索全图探索点、34 副本、65 传承、66 印章、任务链、猎宠、战友与宿敌；NextAction 自动推荐顺路开雾、适级未通本、冲刺印章及战团离线小号双倍满溢提醒（≥140%）；大地图直显未探索迷雾图钉。",
            "【Atlas 2.0 三区清爽版 + 副本世界分布图（/ft dmap）+ 5 标签设置台 + 总览战团快切条】地图重构为清爽 3 区交互下钻并修复标签重叠与缺字；「副本」新增「副本分布图」子菜单，默认艾泽拉斯全景展示全部 34 座经典与无限新本入口位置与打本次数角标（支持切东部王国/卡利姆多、滚轮缩放自动展开黑石山/血色/艾萨拉副本群、一键切换战网全角色合计、看本周团本 CD 与一键 3D 道路导航）；设置面板重做为 5 分类卡片控制台；总览新增战团快捷切换条。",
            "【野外 PvP & 1v1 插旗交互式职业配色甜甜圈饼图】修复野外击杀受害者职业/姓名解析与荣誉击杀去重，在野外 PvP 与 1v1 插旗均上线职业配色环形分布图（悬停高亮职业占比与胜率）；本地伴侣后端同步对齐 PvP/猎宠 CRDT 合并、Web 看板、Excel 与 MCP 史官！",
        },
        itemsEn = {
            "[4-Module LoD Micro-Kernel & Schema v8 Performance] Split the main journal UI into on-demand ForeverTale_UI (0 KB main-window RAM while closed) and English strings into ForeverTale_LocaleEN; added compact Schema v8 rollups, dirty-epoch caching (<1 KB tab switch), coroutine login pipeline, incremental Wax-Seal updates, and compressed TGA media.",
            "[Zero-Backdrop GPU Material Engine & Unified Obsidian Gold Style] Upgraded to zero-backdrop surfaces with circular masks, 3D studio lighting, and unified Obsidian Gold styling; fixed hover-glow whiteout, paperdoll icon smudges, and Outfit Studio tooltip crashes.",
            "[Global Quick-Search (/ft find / Ctrl+K), NextAction Brain & WorldMap Fog Pins] Added sub-millisecond search across zones, 549 DB2 fog spots, 34 dungeons, 65+ Heritage achievements, 66 seals, quests, Hunter pets, allies & rivals; NextAction now recommends near-complete zones, fit dungeons, sprints, and Warband alt rested-XP cap alerts (>=140%).",
            "[Atlas 2.0 3-Zone Layout, Dungeon World Atlas (/ft dmap), 5-Tab Settings & Warband Strip] Streamlined Atlas into a clean 3-zone drill-down; added 'Dungeon Map' under Dungeons plotting all 34 dungeons/raids on Azeroth World / EK / Kalimdor maps with run-count badges, zoom-expanding cluster hubs, Warband Total toggle, raid lockouts & 1-click 3D navigation; redesigned Settings into 5 categorized tabs and added the Overview Warband quick-switch strip.",
            "[Interactive Class-Color Donut Charts for World PvP & 1v1 Duels] Improved World PvP victim class/name attribution & HK deduplication, added interactive class-colored Donut Pie Charts to both World PvP and 1v1 Duels, and synced the Python companion (CRDT merger, SQLite, Web PvP dashboard, Excel sheets & MCP tools).",
        },
    },
    {
        version = "1.6.2",
        date = "2026-12-08",
        titleZh = "双引擎道路折线导航（大地图/小地图）、Polestar 联动 & 暴雪 1.60.1 官方全图探索坐标大修复",
        titleEn = "Dual-Engine Road Navigation Lines (WorldMap/Minimap), Polestar Bridge & Official 1.60.1 Exploration Coordinate Overhaul",
        itemsZh = {
            "【暴雪 1.60.1 官方 DB2 坐标全量重写（修复 74 处偏差 & 补全 206 处缺失）】彻底废弃旧版手写坐标，直接基于无限服 1.60.1 官方客户端 WorldMapOverlay / UiMapAssignment 重建全艾泽拉斯 43 张地图、全部 549 个官方探索点精确坐标（完整覆盖暮色森林黎明森林/阳光树林/静谧花园墓场/密斯特曼托庄园、湿地恐龙岭、艾尔文石碑湖、奥特兰克山头营地等全部经典区域，以及河林、海加尔山、辛德拉 3 张无限服新图），支持中英双语 O(1) 精确命中！",
            "【东瘟疫之地 1.60.1 新阿瓦隆扩图画布校准】针对无限服 1.60.1 东瘟疫东侧扩图导致的整体坐标偏移，通过经典旧世到 1.60.1 精确世界坐标重投影，同步修复东瘟疫全部 22 处探索点、11 处道路节点以及斯坦索姆、圣光之愿礼拜堂、纳克萨玛斯、光影平衡与猎人瘟疫野猪坐标。",
            "【内置双大陆道路拓扑 + A* 寻路 + 零污染大小地图折线】新增 295 节点 / 656 条双向道路网（严格走真实大路、桥梁、隧道、山口与千针升降梯），在大地图与小地图（支持缩放、旋转小地图与圆/方裁剪）绘制黑描边金青折线与离路虚线；悬浮罗盘升级为逐段拐点转向指引，无导航时 0% 空闲 CPU，绝不触发大地图污染！",
            "【Polestar / Shortest Path Forever 公开 API 自动联动】检测到已安装 Polestar 或 Shortest Path Forever 时，点击 ForeverTale 任意导航目标可自动移交地形级寻路并自动隐藏本插件箭头与折线防重叠；全程防战斗锁定，支持设置面板与 /ft nav [lines|bridge|status|clear] 随时自由切换！",
        },
        itemsEn = {
            "[Blizzard 1.60.1 Official DB2 Coordinate Overhaul (74 Severe Fixes + 206 Added)] Replaced legacy hand-typed landmark coordinates with 100% client-verified WorldMapOverlay / UiMapAssignment data covering all 43 exploration zones and all 549 official sub-zones (including Duskwood's Twilight Grove / Brightwood Grove / Tranquil Gardens / Manor Mistmantle, Wetlands' Raptors Ridge, Elwynn's Stone Cairn Lake, plus all WoW Forever new zones: Riverglades, Mount Hyjal & Shen'dralas) with instant ZH + EN exact lookup.",
            "[Eastern Plaguelands 1.60.1 Canvas Re-Projection] Corrected the east-expansion coordinate shift caused by New Avalon in WoW Forever 1.60.1 across all 22 EPL exploration points, 11 EPL road nodes, Stratholme, Light's Hope Chapel, Naxxramas, Balance of Light and Shadow, and Plagued Swine hunter pet coords.",
            "[Built-In Dual-Continent Road Graph, A* Routing & Zero-Taint WorldMap/Minimap Route Lines] Added a lightweight 295-node / 656-edge Azeroth road network (routing along real roads, bridges, tunnels, passes & the Great Lift) with read-only WorldMap & Minimap outlined polylines (zoom, rotating minimap & round/square clipping), solid road vs dashed off-road legs, turn-by-turn compass steering, 0% idle CPU, and zero WorldMapFrame taint.",
            "[Optional Polestar & Shortest Path Forever Public API Bridge] Automatically hands off waypoints via official public runtime APIs when Polestar or Shortest Path Forever is installed (hiding ForeverTale's arrow/lines to prevent overlap), with full combat-lockdown safety and instant toggling in Settings or via /ft nav [lines|bridge|status|clear].",
        },
    },
    {
        version = "1.6.1",
        date = "2026-12-08",
        titleZh = "猎人专属按需宠物图谱（ForeverTale_Pets）、分类传承图鉴、副本等级分层指南 & 全局专业排版升级",
        titleEn = "Hunter-Only On-Demand Pet Codex (ForeverTale_Pets), Categorized Heritage Codex, Level-Tiered Dungeon Guide & Global UI Overhaul",
        itemsZh = {
            "【猎人专属按需宠物图谱（ForeverTale_Pets · LoadOnDemand）】独立同包按需加载子模块，仅猎人角色登录时自动载入（非猎人角色完全不加载、0 内存占用）并在左侧新增「宠物」一级菜单（/ft pet）：涵盖经典 17 大家族修正百科、49 只明星与稀有猎宠 3D 实时展台及一键 3D 罗盘导航、13 项野兽技能 57 级抓捕指南、全艾泽拉斯 297 只野生野兽悬停技能与稀有提示，以及宠物陪伴时长/斩敌/退役纪念编年史！",
            "【「无限传承」重构为专业分类成就图鉴】彻底告别无标签灰色圆圈墙：顶部新增 7 格大类导航栏（全部传承 + 六大支柱），左侧以分组图文卡片直出真实图标、传承名与进度条并支持实时搜索与状态筛选；移除冗余首领墙与免责杂字，右侧升级为全高详情档案（实时达成条件清单 + 内嵌攻略建议 + 一键钉选/导航）！",
            "【「副本指南与首领墙」等级分层 + 当前等级适龄推荐】补全全部 34 座经典与无限服新本精确等级区间，按 5 档推荐等级由低到高清晰分层；新增「★ 当前适龄」一键筛选与顶部可点击「当前 Lv.XX 适龄」KPI 卡片；卡片改为副本名优先并按暴雪难度着色标注等级区间、尾王、入口地图及悬停攻略坐标，一眼看清当前等级该刷哪些本！",
            "【「火漆印章」内联五阶档案 & 全局 854×600 满幅排版治理】移除火漆印章页右侧跨模块重复的酒馆/通缉令填充盒，升级为全高内联五阶进阶档案与前置跳转；修复首领墙、升级与航旅、声望、生活统计、外观衣柜、藏品、金币流水等 7 大页面右侧与底部黑边留白，精简冗余提示文案并根治文字截断与重叠！",
            "【主面板与暴雪系统设置层级修复】将主面板调整为原生窗口标准的 MEDIUM 层级并启用置顶响应，点击「设置」时自动收起主面板、在设置页点击「打开旅行手账」自动切回，彻底解决打开系统设置被主面板遮挡的问题。",
        },
        itemsEn = {
            "[Hunter-Only On-Demand Pet Codex (ForeverTale_Pets · LoadOnDemand)] True LoD companion sub-addon that loads ONLY on Hunter characters (0 KB on non-Hunters) and unlocks a dedicated 'Pets' sidebar chapter (/ft pet): 17 Classic pet family stat/diet modifiers, 49 notable & rare pets with 3D showcase & 3D compass navigation, 13 Beast Training skills (57 trainable ranks), 297 wild beast hover tooltips for unlearned skills & rares, plus live pet bond & retired memorial chronicle!",
            "[Categorized Heritage Achievement Codex] Replaced the unlabeled 65-dot matrix with a 7-tab categorized codex (All Heritage + 6 Master Pillars), grouped named icon+progress cards with live search & status filters, and a full-height right dossier with live Blizzard criteria, embedded strategy guides, and 1-click HUD pin / waypoint navigation.",
            "[Level-Tiered Dungeon Guide & Current-Level Fit Recommendations] Added exact level ranges across all 34 Classic & WoW Forever dungeons/raids organized into 5 chronological level tiers, a clickable 'Lv.XX Fit' KPI card, a '★ My Level' filter pill, dungeon-first cards with WoW difficulty-colored level tags, entrance zones, and hover coordinates/tips.",
            "[Inline Wax-Seal Dossier & Full-Width 854×600 UI Polish] Upgraded Wax Seals with a full-height inline 5-tier progression dossier (removing off-topic tavern/wanted filler), expanded all 7 classic data views to fill the full 854×600 canvas edge-to-edge, removed redundant tutorial clutter, and fixed remaining text truncations across ZH & EN.",
            "[Main Window & Blizzard Settings Layering Fix] Lowered the main window to native MEDIUM strata with SetToplevel(true) and auto-hide/restore transitions when opening Blizzard Settings so the Settings panel is never obscured behind ForeverTale.",
        },
    },
    {
        version = "1.6.0",
        date = "2026-12-06",
        titleZh = "全维度冒险指引与 3D 罗盘导航、三支柱 PvP 中心、66 枚火漆印章 2.0、装备鼠标履历 & 小地图按钮",
        titleEn = "Adventure Guidance & 3D Compass, 3-Pillar PvP Center, 66 Wax Seals 2.0, Gear Tooltips & Minimap Button",
        itemsZh = {
            "【34 首领墙 + 全维度冒险指引 & 3D 导航罗盘箭头】首领墙补全无限服 4 座新 5 人本（挖掘场：湿地 / 沉没之城 / 克罗多克要塞 / 黑喉要塞，支持探地者成就自动点亮与「无限新本」筛选）；新增「冒险指引中心」（/ft guide）涵盖必做任务链实时进度、按职业筛选的阶段神兵、65 项传承推荐与 66 枚印章攻略，并配备原生路标 + 可拖动 360° 旋转罗盘箭头与顺路开雾连点（/ft explore）！",
            "【三支柱 PvP 作战中心（野外 / 战场 / 插旗）】新增独立 PvP 一级模块，完整整合野外荣誉击杀与江湖宿敌、战场对局战绩与声望进度（阿拉希/战歌/奥山实时结算入档），以及 1v1 插旗切磋全九职业胜率克制榜与连胜记录！",
            "【火漆印章 2.0（66 枚体系）& 10 栏清爽左侧导航】升级为 45 枚五阶经典印章 + 7 枚多维复合试炼（1.5 倍积分）+ 6 枚史诗成就总章（2.5 倍积分）+ 8 枚秘藏光辉隐藏彩蛋；左侧一级菜单重构为 10 大直观入口，一键直达无嵌套迷路。",
            "【动态场景 HUD + 独立小地图快捷按钮 + 战网合库金明细】HUD 自动识别 5 人本/团本/战场/坐鸟并切换主题、战报与 5本/小时及 30本/24小时爆本预警；新增独立可拖拽小地图快捷按钮（关掉 HUD 也能随时一键打开，悬停直查战网全角色总金币与分布，支持 /ft minimap）；地精宝库合库卡片与战团顶栏均支持悬停看各小号金币占比与按「金币最多」排序！",
            "【装备鼠标提示履历（/ft tooltip）& 全局天数换算 & 全局音效引擎】悬停背包、角色栏或聊天链接装备时，自动附带获取时间/出处/陪伴时长及跨小号战团履历；全插件满 24 小时自动换算为「天」（如 77h → 3天5h、1020h → 42.5天），并上线 4 分组防刷屏全局音效引擎与离线双倍经验实时推算。",
        },
        itemsEn = {
            "[34-Boss Wall, Adventure Guidance Hub & 3D Compass Arrow] Added all 4 missing WoW Forever 5-man dungeons (Excavation Site: Wetlands, Drowned City, Kroldok Keep, Blackmaw Hold) with Delver auto-clear; added Adventure Guide (/ft guide) for live quest chains, class-filtered gear milestones, 65 Heritage tips & 66 Seal guides, plus native waypoints & a draggable 360° rotating Compass Arrow with fog-gap exploration chains (/ft explore)!",
            "[3-Pillar PvP Combat Center (World / Battlegrounds / Duels)] Dedicated PvP chapter uniting universal World & BG Honor Kills with Rivals Ledger, Battleground match archives & faction mastery, and 1v1 Duel records with 9-class matchup winrates & streaks!",
            "[Wax-Seal Mastery 2.0 (66 Seals) & 10-Tab Sidebar] Expanded to 45 retuned classic seals + 7 compound multi-metric trials (1.5x) + 6 Grand Meta-Seals (2.5x) + 8 Secret Feats of Strength, alongside a crisp 10-tab primary sidebar.",
            "[Dynamic Context HUD, Standalone Minimap Button & Warband Gold Breakdown] Auto-adapting HUD for Dungeons/Raids/BGs/Flights with 5/hr & 30/day instance cap guard; new standalone draggable Minimap Button (/ft minimap) independent of HUD with hover Warband Gold split & dynamic Quick Menu; hoverable per-alt gold share breakdown in Treasury & Warband + 'Most Gold' sort!",
            "[Gear Tooltip Chronicle (/ft tooltip), Days Duration Formatting & Global Audio] Hovering gear shows acquisition date, source, companionship lifetime & cross-alt history; all durations >= 24h cleanly convert to Days (e.g. 77h -> 3d 5h, 1020h -> 42.5d); added 4-group native audio engine & offline Rested XP projection.",
        },
    },
    {
        version = "1.5.0",
        date = "2026-12-03",
        titleZh = "「一页一景」活体 RPG 手账大改版 & 时光试衣镜（1–60 等级装备快照）",
        titleEn = "Living RPG Codex Visual Overhaul & Time Mirror (1–60 Level Gear Snapshots)",
        itemsZh = {
            "【左侧二级折叠菜单 + 全幅 854×600 画布】所有模块子页面收纳进左侧折叠二级导航（山河行纪 / 兵器与藏品 / 艾泽浮生录 / 地精宝库 / 薪火传承），彻底移除右侧顶部冗余页签，每一页都拥有更宽敞通透的展示空间！",
            "【时光试衣镜（1–60 等级装备快照）】升级时自动抓拍全身 19 槽原装装备与幻化外观！四周是经典魔兽 C 键纸娃娃（悬停原装 Tooltip、绿标「新」高亮本级换装），中央原生 3D 角色通过 DressUpModel 真实换上当年的全套行头（支持 360° 拖动旋转），并支持「> 播放 1->60 成长变装回放」与 /ft snap [等级] 直达！",
            "【独立整页：自由幻化试衣间（/ft studio）& 武器进化谱系 & 全页 3D 坐骑展馆】新增独立「幻化试衣间」：点击全身 14 个部位格子即可弹出支持关键词即时搜索、武器子分类与收藏筛选的装备库，边选边在左侧 3D 模特实时试穿（支持隐藏头盔/披风、整套保存/覆盖/一键换上），右侧更内置暴雪经典套装 & 1–60 历史快照模板一键试衣！另有独立整页「武器进化谱系」与 4×4 全页「3D 坐骑展馆」。",
            "【山河行纪 · 滚轮缩放拖拽 & 全区域热力图】暴雪原版实景双大陆地图全面支持鼠标滚轮放大缩小（100%–300%）、左键拖拽平移与右键一键还原；「任务 & 足迹热力」「死亡修罗场」升级为全区域真实地理边界着色热力图，单图死亡热力支持多层热云叠加定位野外倒下坐标！",
            "【艾泽浮生录 · 45 枚五阶火漆印章成长体系】45 条进阶线共 212 阶（凡铜→秘银→鎏金→紫晶→传世赤金），每阶拥有专属进化称号与文案（如坐骑线：初试鞍马→轻骑游侠→策马奔腾→皇家御马官→万骥之主）与藏家段位！左键展开进阶档案与晒公会，右键快捷佩戴至首页 3D 封面。",
            "【地精宝库 · 6 大传承支柱 · 群英族谱 & 反馈通道】中文客户端金币全面显示 xx金xx银xx铜，任务赏金流水记录任务名与原生 Tooltip；动态倾斜黄金天平配梦想宝箱；6 大支柱汇总 65 枚暴雪真实成就图标；群英族谱 3D + 离线 19 槽巡检；顶栏「反馈」一键复制 CurseForge / GitHub 链接。",
        },
        itemsEn = {
            "[2-Level Accordion Sidebar & Full 854×600 Canvas] Moved all sub-tabs into a clean collapsible left sidebar across Atlas, Armory, Life Saga, Treasury, and Heritage, freeing full spacious height on every page!",
            "[Time Mirror — Lv.1–60 Gear Snapshots] Automatically snapshots all 19 paperdoll slots on every level-up! Browse any level with Classic C-key tooltips & 'New' upgrade badges while a live 3D DressUpModel genuinely wears your past gear, plus animated 1->60 replay (/ft snap [level]).",
            "[Full-Page 3D Transmog Studio (/ft studio), Weapon Lineage & 3D Mount Museum] Brand-new interactive Transmog Studio: click any of the 14 paperdoll slots for a searchable gear picker with live 3D try-on, hide helm/cloak toggles, 1-click Blizzard Set & Lv.1–60 Snapshot templates, and account-wide saved outfit plans — alongside dedicated full-page Weapon Lineage & 4×4 3D Mount Museum!",
            "[Zoomable Blizzard Atlas & Whole-Zone Area Heatmaps] Smooth mouse-wheel zoom (100%–300%), left-drag panning, and right-click reset; Quest & Death Heatmaps shade entire geographic zone regions via Blizzard's live map silhouettes, with additive hotspot clouds in single-zone death zoom!",
            "[45-Line 5-Tier Evolving Wax-Seal System] 45 evolving lines across 212 collectible star tiers (Bronze -> Silver -> Gold -> Purple -> Legendary Ember-Gold) with bespoke evolving titles, Collector Mastery Ranks, clickable Progression Dossiers, and silent Tier-Up alerts!",
            "[Goblin Vault, 6-Pillar Heritage, Campfire 3D Paperdoll & In-Game Feedback] Native quest tooltips in Gold Ledger; tilted brass scale & mount dream chest; 6 Master Heritage Pillars with 65 real Blizzard icons; online 3D + offline 19-slot alt inspection; and 1-click CurseForge / GitHub feedback links (/ft feedback).",
        },
    },
    {
        version = "1.4.0",
        date = "2026-12-02",
        titleZh = "全模块三级下钻深度架构、同行战友故人重逢 & 口径统一",
        titleEn = "3-Level Drill-Down Architecture, Companions Reunion & Data Integrity",
        itemsZh = {
            "【三级下钻 + 面包屑导航】全 7 大模块告别“一级指标墙”：支持「章节总览 -> 专题分析页 -> 单条档案/游戏内联动」，所有可下钻 KPI、柱图与条目自带悬停金边与 > 引导，按需懒加载零登录卡顿。",
            "【兵器谱全套深钻】坐骑支持按来源/移动形态拆解、筛选未收集掉落与非战斗一键召唤；衣柜支持查看已收集+未收集外观、按出处筛选、一键打开暴雪试衣间试穿与经典套装雷达；小宠物支持 10 家族分析与一键召唤；点击任意传家宝可查该栏位 1–60 级完整换装进化链。",
            "【同行战友录 & 故人重逢】静默记录 5 人本、团本与野外小队并肩队友的同打副本、首领与时长；隔日或跨月再遇老队友时自动轻声提醒「上次何时同打过哪个副本」（支持跨角色战网记忆、团本防刷屏汇总与战友备注），并与 30 首领墙双向关联！",
            "【成长复盘 / 金币流水 / 战网小号巡检】山河行纪支持点任意等级柱条看单级成长切片、点地图看单图旅行档案与航旅流水；行囊金簿支持按分类/收支/等级下钻逐笔流水；群英族谱支持不小退直查小号全身 17 件实装 Tooltip、本周团本 CD、双专业与背包空位；编年史档案馆支持编辑随笔并一键置顶为手账卡片金句。",
            "【数据口径全局统一 & /ft audit】薪火传承拆分为「传承点 X/65（6 大板块拆解，对齐 Y 面板）」与「单图探索 Y/43（东西大陆+差1-3处雷达，补齐河林/海加尔山/辛德拉/泽风岛）」；总览/手账/目标统一以暴雪官方生涯统计为准，时间统计对齐 /played（取消挂机剔除），强化野外江湖恩怨防误报，新增 /ft audit 只读客户端审计工具。",
        },
        itemsEn = {
            "[3-Level Drill-Down + Breadcrumbs] Upgraded all 7 chapters from static Level-1 walls into interactive Level 1 -> Level 2 -> Level 3 drill-downs with hover highlights, breadcrumb navigation, and lazy on-demand loading.",
            "[Armory Deep Views] Mounts breakdown by source & type with missing-drop filters and 1-click summon; Wardrobe collected + missing appearances with source filters, Blizzard Dressing Room preview & Classic Sets radar; 10-family Pet Ecology with 1-click summon; Toy Box browser; Per-Slot Lv.1–60 Gear Upgrade Lineage.",
            "[Dungeon Companions & Old Friend Reunion] Passively tracks 5-man, raid, and open-world teammates (dungeons run, bosses killed, hours together) and warmly reminds you when & which dungeon you last ran together when meeting again later (even across alts!), bidirectionally linked with the 30-Boss Wall.",
            "[Level Slices, Gold Ledger, Alt Inspector & Archive] Click any level bar for a full Level Slice, any zone for a Zone Dossier, any gold category for transaction logs, any alt in Lineage for offline 17-slot Gear Tooltips + weekly raid lockouts + professions/bags, and edit or pin any custom note as your Travel Postcard quote.",
            "[Unified Data Truth & /ft audit] Split Heritage into 65 Legacy Points + 43 Zone Explores (incl. Riverglades, Mount Hyjal, Shen'dralas, Zephras Isle), unified lifetime stats to official Blizzard career numbers, aligned time tracking with /played, hardened open-world PvP Rivals, and added /ft audit.",
        },
    },
    {
        version = "1.2.6",
        date = "2026-12-02",
        titleZh = "传家宝来源精准修复 & 侧栏版本排版优化",
        titleEn = "Heirloom Origin Fix & Sidebar Polish",
        itemsZh = {
            "修复兵器谱「传家宝寿命」把装插件前已在身的老装备误标为首次建档所在地图（如全显示「入手于暴风城监狱」）的问题；内置老存档自动修正，完整保留已累计陪伴时长与击杀数。",
            "新增零 CLEU 的本人拾取监听：副本或野外新摸到的装备就算回主城才穿，也能精准记录真实掉落地图（入手于某副本），拍卖行/换装则诚实标注「披挂于某地」。",
            "传家宝列表新增「佩戴中」实时绿字标签，清晰区分当前同步计时的在身装备与已退役装备。",
            "修复主面板左上角版本号与「更新日志」挤压截断的问题，并统一中文标题为「艾泽拉斯旅行手账」。",
        },
        itemsEn = {
            "Fixed Armory Heirlooms falsely labeling pre-existing gear worn before addon setup with your initial login zone; automatically heals legacy saves while preserving accumulated worn hours and kills.",
            "Added lightweight self-loot origin tracking (zero CLEU) so dungeon/world drops equipped later in town still credit their real drop zone, while non-loot swaps honestly display where they were equipped.",
            "Added a live green 'Equipped' badge on actively worn Heirlooms so active timers vs retired gear are clear at a glance.",
            "Fixed top-left sidebar version label truncation next to the Changelog button.",
        },
    },
    {
        version = "1.2.5",
        date = "2026-12-02",
        titleZh = "关键时刻自动截图 & 游戏内更新日志",
        titleEn = "Auto-Screenshot on Key Moments & In-Game Changelog",
        itemsZh = {
            "新增「高光时刻自动截图」（设置面板默认关闭，内置 10 秒防连拍冷却，截图保存于魔兽 Screenshots 目录）。",
            "6 大事件独立可配置：升级瞬间、副本尾王首杀、副本全部首领、野外首次击杀敌对玩家、野外复仇反杀宿敌、传承成就与地图制霸。",
            "PvP 自动截图严格限定野外，自动排除战场、竞技场与副本；同一敌对玩家野外首次击杀仅拍一次，复仇按冷却留影。",
            "新增游戏内更新日志与新版上线弹窗提醒（每版全战网仅提醒一次），可随时在主面板左上角版本号、设置或 /ft changelog 查阅全部版本记录。",
            "设置面板升级为可滚动画布，支持鼠标滚轮，任意缩放比例下不裁切。",
        },
        itemsEn = {
            "Added configurable Auto-Screenshot on Key Moments (opt-in default OFF, 10s anti-spam cooldown, saves to WoW Screenshots/).",
            "Six independently toggleable triggers: Level-Up, Final Boss 1st Kill, All Dungeon/Raid Bosses, First Open-World PvP Kill, Open-World Rival Revenge, and Heritage & Exploration.",
            "PvP captures strictly require Open World (excluding battlegrounds, arenas, and instances); first kill per opponent captures once, revenge follows cooldown.",
            "Added this in-game Changelog viewer and once-per-version What's New login popup (reopen anytime via sidebar version badge, Settings, or /ft changelog).",
            "Upgraded the Blizzard Settings panel to a scrollable canvas so options never clip at any UI scale.",
        },
    },
    {
        version = "1.2.4",
        date = "2026-12-02",
        titleZh = "江湖恩怨录精准捕获 & 升级配置保护",
        titleEn = "PvP Rivals Capture Overhaul & Settings Preservation",
        itemsZh = {
            "统一敌对阵营玩家识别逻辑，未开启 PvP 标记的敌对阵营玩家也能正常记入宿敌与触发全屏预警。",
            "新增零 CLEU 的多源敌对捕捉与 60 秒袭击者窗口，补齐野外偷袭阵亡归因。",
            "修复中文客户端荣誉击杀解析，首次野外击败敌对玩家自动记入恩怨录（1胜 0负），新增 /ft rival status 诊断。",
            "优化版本升级迁移逻辑，完整保留玩家原有的公会播报偏好设置。",
        },
        itemsEn = {
            "Unified opposite-faction player detection so unflagged enemy players work cleanly with + Target, /ft rival, and proximity radar.",
            "Added zero-CLEU multi-source hostile tracking and a 60s attacker window for reliable world PvP death attribution.",
            "Fixed zhCN Honor Kill parsing, auto-logged first PvP victories (1W 0L), and added /ft rival status diagnostics.",
            "Preserved existing players' saved Guild Announcement preference cleanly across upgrades.",
        },
    },
    {
        version = "1.2.3",
        date = "2026-12-01",
        titleZh = "全局品牌统一 & 全面实机体验打磨",
        titleEn = "Global Brand Unification & Real-Screenshot QA Polish",
        itemsZh = {
            "全局名称统一为 ForeverTale，优化总览、生活志、兵器谱、手账卡片与设置的排版细节。",
            "修复升级柱状图等级偏移、兵器谱衣柜 O(1) 内存优化与实穿护甲兜底统计、双源首领墙同步。",
            "旅途随笔新增一键删除按钮，传承清单改为清晰的圆点与星标展示。",
        },
        itemsEn = {
            "Unified global branding strictly to ForeverTale and polished spacing across Overview, Life Saga, Armory, Postcard, and Settings.",
            "Fixed level bar-chart X-axis off-by-one, optimized Wardrobe scan to O(1) memory with worn-armor fallback, and dual-source synced Boss Wall.",
            "Added 1-click delete for custom journal notes and refreshed Heritage criteria markers.",
        },
    },
    {
        version = "1.2.2",
        date = "2026-12-01",
        titleZh = "专属暗金徽标 & 尾王专属庆典",
        titleEn = "Custom Brand Emblem & Final-Boss-Only Ceremonies",
        itemsZh = {
            "上线手绘黑金罗盘羽毛笔专属徽标（覆盖插件列表、主面板、手账卡片与横幅）。",
            "副本首杀纪念弹窗与公会播报聚焦至副本与团本尾王，小首领静默记录不打扰推本。",
        },
        itemsEn = {
            "Introduced the custom hand-painted obsidian-and-gold ForeverTale emblem across AddOn list, sidebar, Postcard, and banners.",
            "Scoped boss celebration popups and guild broadcasts strictly to dungeon and raid final bosses so mini-bosses stay unobtrusive.",
        },
    },
    {
        version = "1.2.1",
        date = "2026-12-01",
        titleZh = "典籍手卷风侧栏导航",
        titleEn = "Classic Scroll Navigation Theme",
        itemsZh = {
            "全套侧栏升级为典籍手卷风：行者小传 / 山河行纪 / 行囊金簿 / 兵器谱 / 艾泽浮生录 / 薪火传承 / 群英族谱。",
        },
        itemsEn = {
            "Unified all sidebar chapters into a classic scroll-chronicle theme: Chronicle, Wanderings, Treasury, Armory, Life Saga, Heritage, and Lineage.",
        },
    },
    {
        version = "1.2.0",
        date = "2026-12-01",
        titleZh = "江湖恩怨录 & 宿敌现身全屏猩红预警",
        titleEn = "PvP Rivals Ledger & Full-Screen Crimson Proximity Alert",
        itemsZh = {
            "新增敌对阵营玩家「江湖恩怨录」，自动记录野外结怨对象与胜负战绩，支持 /ft rival 手动记仇与备注。",
            "宿敌再次出现在附近视野时触发三层全屏猩红脉冲、警报横幅与提示音（不拦截点击，30 秒防刷屏）。",
        },
        itemsEn = {
            "Added the enemy-faction PvP Rivals ledger with automatic world death logging, /ft rival watchlist notes, and head-to-head W/L records.",
            "Triggers a combat-safe, click-through full-screen crimson edge pulse, alert banner, and sound cue whenever a rival enters view (30s cooldown).",
        },
    },
    {
        version = "1.1.0",
        date = "2026-12-01",
        titleZh = "艾泽拉斯生活志、30 首领墙与个人小目标",
        titleEn = "Azeroth Life Chronicle, 30-Boss Wall & Personal Goals",
        itemsZh = {
            "解锁全部 197 项战网官方生涯统计，支持今日与本级增量对比、全周期财富结构与野外生活彩蛋。",
            "新增 30 位经典与无限服原创副本首领打卡墙、战网跨角色生涯总账、HUD 个人小目标与满级 60 级模式。",
            "新增轻量公会报喜（/ft share / /ft announce）。",
        },
        itemsEn = {
            "Unlocked all 197 native Battle.net career statistics with daily/level deltas, lifetime gold breakdown, and wilderness trivia.",
            "Added the 30-Boss Dungeon & Raid Wall (22 Classic + 8 WoW Forever), account-wide career totals, HUD Personal Goals, and Lv.60 Endgame HUD.",
            "Added tasteful guild sharing & milestone announcements (/ft share, /ft announce).",
        },
    },
    {
        version = "1.0.0",
        date = "2026-12-01",
        titleZh = "中英双语 & 战网生涯档案正式发布",
        titleEn = "Full Bilingual Support & Battle.net Career Profile",
        itemsZh = {
            "完整支持简体中文与英文界面，支持 /ft lang 实时切换。",
            "新增战网服务器直读生涯档案（历史任务、坐骑宠物玩具、全阵营声望、专业配方）与旅行手账一键纯净截图。",
        },
        itemsEn = {
            "Added full Chinese & English localization with live /ft lang switching.",
            "Added server-persisted Battle.net career profile (quests, collections, reputations, professions) and one-click Clean Screenshot Travel Postcard.",
        },
    },
}

local changelogFrame = nil
local isPopupMode = false
local pendingPopupAfterCombat = false

local function ApplyBox(frame, bg, border, edgeSize, opts)
    if AC.Surface and AC.Surface.Skin then
        AC.Surface.Skin(frame, bg, border, edgeSize or 1, opts)
        return
    end
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false,
            edgeSize = edgeSize or 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 0.96)
        frame:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 0.90)
    end
end

local function AddGoldCorners(parent, len)
    if AC.Surface and AC.Surface.AddCornerFiligree then
        return AC.Surface.AddCornerFiligree(parent, len or 14, 2)
    end
end

local function CreateBtn(parent, text, w, h, primary, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(w, h)
    if primary then
        ApplyBox(btn, { 0.85, 0.65, 0.24, 1 }, { 0.98, 0.84, 0.46, 1 }, 1)
    else
        ApplyBox(btn, { 0.14, 0.12, 0.10, 0.96 }, { 0.64, 0.50, 0.26, 0.90 }, 1)
    end
    btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.label:SetPoint("CENTER", 0, 0)
    btn.label:SetText(text)
    if primary then
        btn.label:SetTextColor(0.10, 0.08, 0.04)
    else
        btn.label:SetTextColor(0.93, 0.85, 0.66)
    end
    btn:SetScript("OnEnter", function(self)
        if primary then
            self:SetBackdropColor(0.95, 0.76, 0.34, 1)
        else
            self:SetBackdropColor(0.24, 0.19, 0.12, 1)
            self:SetBackdropBorderColor(0.96, 0.78, 0.36, 1)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if primary then
            self:SetBackdropColor(0.85, 0.65, 0.24, 1)
        else
            self:SetBackdropColor(0.14, 0.12, 0.10, 0.96)
            self:SetBackdropBorderColor(0.64, 0.50, 0.26, 0.90)
        end
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MarkVersionSeen()
    if AC.SetSetting and AC.VERSION then
        AC.SetSetting("lastSeenChangelogVersion", AC.VERSION)
    end
end

local function EstimateWrappedLines(text, maxCharsPerLine)
    if not text or text == "" then return 1 end
    local units = 0
    local i = 1
    local len = #text
    while i <= len do
        local b = text:byte(i)
        if b and b >= 224 then
            units = units + 1.85
            i = i + 3
        elseif b and b >= 192 then
            units = units + 1.4
            i = i + 2
        else
            units = units + 1
            i = i + 1
        end
    end
    return math.max(1, math.ceil(units / maxCharsPerLine))
end

local function PopulateEntries(f, latestOnly)
    local content = f.scrollContent
    if f.entryFrames then
        for i = 1, #f.entryFrames do
            f.entryFrames[i]:Hide()
            f.entryFrames[i]:SetParent(nil)
        end
    end
    f.entryFrames = {}

    local isEn = AC.IsEnglish and AC.IsEnglish() or false
    local entries = AC.CHANGELOG or {}
    local count = latestOnly and math.min(1, #entries) or #entries
    local cardW = 472
    local prevCard = nil
    local totalContentH = 4

    for idx = 1, count do
        local rel = entries[idx]
        local items = (isEn and rel.itemsEn) or rel.itemsZh or {}
        local headline = (isEn and rel.titleEn) or rel.titleZh or ""
        local isCurrent = (rel.version == AC.VERSION)

        local card = CreateFrame("Frame", nil, content)
        card:SetWidth(cardW)
        if prevCard then
            card:SetPoint("TOPLEFT", prevCard, "BOTTOMLEFT", 0, -10)
        else
            card:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -4)
        end
        if isCurrent then
            ApplyBox(card, { 0.11, 0.095, 0.075, 0.96 }, { 0.78, 0.62, 0.28, 0.95 }, 1)
        else
            ApplyBox(card, { 0.085, 0.078, 0.068, 0.92 }, { 0.34, 0.28, 0.18, 0.72 }, 1)
        end

        local verText = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        verText:SetPoint("TOPLEFT", 12, -10)
        if isCurrent then
            verText:SetText(string.format("|cFFF0CB7Ev%s|r  |cFF4ADE80%s|r", rel.version, L["当前版本"]))
        else
            verText:SetText(string.format("|cFFD8C294v%s|r", rel.version))
        end

        local dateText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        dateText:SetPoint("TOPRIGHT", -12, -11)
        dateText:SetTextColor(0.58, 0.54, 0.46)
        dateText:SetText(rel.date or "")

        local titleText = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        titleText:SetPoint("TOPLEFT", 12, -30)
        titleText:SetWidth(cardW - 24)
        titleText:SetJustifyH("LEFT")
        titleText:SetWordWrap(true)
        if titleText.SetSpacing then titleText:SetSpacing(2) end
        titleText:SetTextColor(0.97, 0.90, 0.74)
        titleText:SetText(headline)

        local titleChars = isEn and 52 or 38
        local estTitleLines = EstimateWrappedLines(headline, titleChars)
        local measuredTitle = titleText.GetStringHeight and titleText:GetStringHeight() or 0
        local titleH = math.max(measuredTitle, estTitleLines * 18)

        local titleDiv = card:CreateTexture(nil, "ARTWORK")
        titleDiv:SetPoint("TOPLEFT", titleText, "BOTTOMLEFT", 0, -6)
        titleDiv:SetSize(cardW - 24, 1)
        titleDiv:SetColorTexture(isCurrent and 0.72 or 0.42, isCurrent and 0.56 or 0.34, isCurrent and 0.24 or 0.20, 0.36)

        local totalH = 30 + titleH + 14
        local prevAnchor = titleDiv
        local charsPerLine = isEn and 56 or 42
        for j = 1, #items do
            local bullet = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            if j == 1 then
                bullet:SetPoint("TOPLEFT", prevAnchor, "BOTTOMLEFT", 2, -7)
            else
                bullet:SetPoint("TOPLEFT", prevAnchor, "BOTTOMLEFT", 0, -7)
            end
            bullet:SetWidth(cardW - 28)
            bullet:SetJustifyH("LEFT")
            bullet:SetWordWrap(true)
            if bullet.SetSpacing then bullet:SetSpacing(2) end
            bullet:SetTextColor(0.84, 0.80, 0.72)
            bullet:SetText("· " .. items[j])
            prevAnchor = bullet

            local estLines = EstimateWrappedLines("· " .. items[j], charsPerLine)
            local measured = bullet.GetStringHeight and bullet:GetStringHeight() or 0
            local h = math.max(measured, estLines * 16)
            totalH = totalH + h + 7
        end

        local cardH = math.max(82, math.ceil(totalH + 10))
        card:SetHeight(cardH)
        table.insert(f.entryFrames, card)
        prevCard = card
        totalContentH = totalContentH + cardH + 10
    end

    content:SetHeight(math.max(260, math.ceil(totalContentH + 8)))
    if f.scrollFrame and f.scrollFrame.SetVerticalScroll then
        f.scrollFrame:SetVerticalScroll(0)
    end
end

local function EnsureChangelogFrame()
    if changelogFrame then
        return changelogFrame
    end

    local f = CreateFrame("Frame", "ForeverTaleChangelogFrame", UIParent)
    f:SetSize(534, 446)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 24)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(92)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBox(f, { 0.06, 0.054, 0.046, 0.98 }, { 0.78, 0.62, 0.28, 0.96 }, 2, { role = "hero", grain = true, shadow = true, shadowSpread = 12 })
    AddGoldCorners(f, 14)

    -- Header Bar
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 16, -14)
    icon:SetTexture(AC.LOGO_TEXTURE)
    icon:SetTexCoord(0.03, 0.97, 0.03, 0.97)

    f.titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.titleText:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
    f.titleText:SetTextColor(0.96, 0.80, 0.42)

    f.subText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.subText:SetPoint("TOPLEFT", f.titleText, "BOTTOMLEFT", 0, -3)
    f.subText:SetTextColor(0.68, 0.64, 0.56)

    local closeBtn = CreateBtn(f, "×", 24, 24, false, function()
        MarkVersionSeen()
        f:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -12, -12)

    local divider = f:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 14, -52)
    divider:SetPoint("TOPRIGHT", -14, -52)
    divider:SetHeight(1)
    divider:SetColorTexture(0.55, 0.44, 0.22, 0.55)

    -- Scrollable Body
    local scrollFrame = CreateFrame("ScrollFrame", "ForeverTaleChangelogScroll", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -60)
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -34, 52)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll() or 0
        local maxScroll = self:GetVerticalScrollRange() or 0
        local nextVal = cur - (delta * 36)
        if nextVal < 0 then nextVal = 0 end
        if nextVal > maxScroll then nextVal = maxScroll end
        self:SetVerticalScroll(nextVal)
    end)
    f.scrollFrame = scrollFrame

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(478, 300)
    scrollFrame:SetScrollChild(content)
    f.scrollContent = content

    -- Bottom Action Bar
    local bottomLine = f:CreateTexture(nil, "ARTWORK")
    bottomLine:SetPoint("BOTTOMLEFT", 14, 46)
    bottomLine:SetPoint("BOTTOMRIGHT", -14, 46)
    bottomLine:SetHeight(1)
    bottomLine:SetColorTexture(0.55, 0.44, 0.22, 0.45)

    f.okBtn = CreateBtn(f, L["我知道了"], 104, 28, true, function()
        MarkVersionSeen()
        f:Hide()
    end)
    f.okBtn:SetPoint("BOTTOMRIGHT", -16, 12)

    f.cfgBtn = CreateBtn(f, L["前往设置"], 88, 28, false, function()
        MarkVersionSeen()
        f:Hide()
        if AC.OpenSettings then AC.OpenSettings() end
    end)
    f.cfgBtn:SetPoint("RIGHT", f.okBtn, "LEFT", -8, 0)

    f.fbBtn = CreateBtn(f, L["反馈与建议"], 96, 28, false, function()
        MarkVersionSeen()
        if AC.ShowFeedbackDialog then AC.ShowFeedbackDialog() end
    end)
    f.fbBtn:SetPoint("RIGHT", f.cfgBtn, "LEFT", -8, 0)

    f.historyBtn = CreateBtn(f, L["查看全部版本"], 114, 28, false, function()
        MarkVersionSeen()
        AC.ShowChangelog(false)
    end)
    f.historyBtn:SetPoint("BOTTOMLEFT", 16, 12)

    f:SetScript("OnHide", function()
        if isPopupMode then
            MarkVersionSeen()
            isPopupMode = false
        end
    end)

    f:Hide()
    changelogFrame = f
    AC.changelogFrame = f
    return f
end

function AC.ToggleChangelog(popupMode)
    if changelogFrame and changelogFrame.IsShown and changelogFrame:IsShown() then
        changelogFrame:Hide()
    else
        AC.ShowChangelog(popupMode)
    end
end

function AC.ShowChangelog(popupMode)
    local f = EnsureChangelogFrame()
    isPopupMode = (popupMode == true)

    if isPopupMode then
        f.titleText:SetText(string.format(L["ForeverTale v%s 新版本已更新"], AC.VERSION))
        f.subText:SetText(L["每版全战网仅弹窗提醒一次 · 可随时输入 /ft changelog 回看"])
        f.historyBtn:Show()
    else
        f.titleText:SetText(string.format(L["ForeverTale 更新日志 · v%s"], AC.VERSION))
        f.subText:SetText(L["记录每一次版本进化 · 输入 /ft changelog 可随时查阅"])
        f.historyBtn:Hide()
    end

    f.okBtn.label:SetText(isPopupMode and L["我知道了"] or L["关闭"])
    f.cfgBtn.label:SetText(L["前往设置"])
    if f.fbBtn then f.fbBtn.label:SetText(L["反馈与建议"]) end
    f.historyBtn.label:SetText(L["查看全部版本"])

    f:Show()
    PopulateEntries(f, isPopupMode)
    if f.Raise then f:Raise() end
end

function AC.CheckAndShowUpdatePopup()
    if not AC.GetSetting or AC.GetSetting("quietMode") or not AC.GetSetting("showUpdatePopup") then
        return false, "disabled"
    end
    local seen = AC.GetSetting("lastSeenChangelogVersion")
    if seen == AC.VERSION then
        return false, "already_seen"
    end
    if type(InCombatLockdown) == "function" and AC.SafeBool(AC.SafeCall(InCombatLockdown)) == true then
        pendingPopupAfterCombat = true
        return false, "deferred_combat"
    end
    AC.ShowChangelog(true)
    return true, "shown"
end

-- Note: Initial PLAYER_LOGIN popup check is handled lazily in kernel Core/UILoader.lua
-- so ForeverTale_UI is NEVER loaded at login unless the player hasn't seen AC.VERSION yet.

AC.RegisterEvent("PLAYER_REGEN_ENABLED", function()
    if pendingPopupAfterCombat then
        pendingPopupAfterCombat = false
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(1.2, function()
                AC.CheckAndShowUpdatePopup()
            end)
        else
            AC.CheckAndShowUpdatePopup()
        end
    end
end)
