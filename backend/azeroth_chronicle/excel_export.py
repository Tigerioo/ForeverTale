"""Export ForeverTale adventure records into a styled multi-sheet Excel (.xlsx) workbook."""

from __future__ import annotations

import argparse
import io
from datetime import datetime
from pathlib import Path
from typing import Any
from urllib.parse import quote

from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter

from . import career_stats
from .analytics import ChronicleAnalytics
from .db import DEFAULT_DB_PATH, get_connection, init_db
from .sync import discover_saved_variables, sync_lua_file

GOLD_CAT_LABELS: dict[str, str] = {
    "quest": "任务赏金",
    "loot": "拾取与掉落",
    "vendor": "商人买卖",
    "repair": "装备修理",
    "flight": "鸟点飞行",
    "taxi": "鸟点飞行",
    "mount": "坐骑骑术",
    "trainer": "技能训练",
    "ah": "拍卖行",
    "auction": "拍卖行",
    "mail": "邮件往来",
    "trade": "玩家交易",
    "other": "其他收支",
}

MILESTONE_LABELS: dict[str, str] = {
    "custom_note": "旅途随笔",
    "level_up": "等级提升",
    "boss_kill": "首领击败",
    "nemesis_revenge": "宿敌复仇",
    "heritage_explore": "地图探索传承",
    "heritage_challenge": "传承挑战",
    "achievement": "成就达成",
    "wealth": "财富里程碑",
    "first_mount": "坐骑里程碑",
    "quest_count": "任务里程碑",
    "flight_count": "航旅里程碑",
    "gear_breakthrough": "装备突破",
}

_HEADER_FILL = PatternFill("solid", fgColor="231C14")
_HEADER_FONT = Font(name="PingFang SC", size=11, bold=True, color="F2CF7E")
_SECTION_FILL = PatternFill("solid", fgColor="EFE6D5")
_SECTION_FONT = Font(name="PingFang SC", size=11, bold=True, color="4A3514")
_BODY_FONT = Font(name="PingFang SC", size=10, color="1F2937")
_ZEBRA_FILL = PatternFill("solid", fgColor="FAF8F3")
_BORDER_SIDE = Side(style="thin", color="DDD4C3")
_CELL_BORDER = Border(left=_BORDER_SIDE, right=_BORDER_SIDE, top=_BORDER_SIDE, bottom=_BORDER_SIDE)


def _fmt_iso(ts: str | None) -> str:
    if not ts:
        return ""
    return ts.replace("T", " ")[:19]


def _copper_to_gold(copper: int | None) -> float:
    return round((copper or 0) / 10000.0, 4)


def _style_table_sheet(ws, headers: list[str], rows: list[list[Any]], col_widths: list[int] | None = None) -> None:
    ws.append(headers)
    for col_idx in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=col_idx)
        cell.fill = _HEADER_FILL
        cell.font = _HEADER_FONT
        cell.alignment = Alignment(horizontal="center", vertical="center")
        cell.border = _CELL_BORDER
    ws.row_dimensions[1].height = 24

    for r_idx, row_vals in enumerate(rows, start=2):
        ws.append(row_vals)
        is_zebra = (r_idx % 2 == 1)
        for c_idx in range(1, len(headers) + 1):
            cell = ws.cell(row=r_idx, column=c_idx)
            cell.font = _BODY_FONT
            cell.border = _CELL_BORDER
            if is_zebra:
                cell.fill = _ZEBRA_FILL
            val = cell.value
            if isinstance(val, (int, float)):
                cell.alignment = Alignment(horizontal="right", vertical="center")
            else:
                cell.alignment = Alignment(horizontal="left", vertical="center")

    ws.freeze_panes = "A2"
    if rows:
        ws.auto_filter.ref = f"A1:{get_column_letter(len(headers))}{len(rows) + 1}"

    for c_idx, h in enumerate(headers, start=1):
        if col_widths and c_idx <= len(col_widths):
            width = col_widths[c_idx - 1]
        else:
            max_len = len(str(h)) * 2
            for row_vals in rows[:200]:
                if c_idx - 1 < len(row_vals) and row_vals[c_idx - 1] is not None:
                    s = str(row_vals[c_idx - 1])
                    est = sum(2 if ord(ch) > 127 else 1 for ch in s)
                    max_len = max(max_len, est)
            width = min(48, max(12, max_len + 4))
        ws.column_dimensions[get_column_letter(c_idx)].width = width


def build_character_workbook(
    db_path: Path | str = DEFAULT_DB_PATH,
    character: str | None = None,
) -> tuple[str, Workbook]:
    """Build a multi-sheet styled openpyxl Workbook for the specified (or latest) character."""
    init_db(db_path)
    analytics = ChronicleAnalytics(db_path)
    char_guid = analytics.resolve_char_guid(character)
    if not char_guid:
        if character and analytics.list_characters():
            raise ValueError("角色未找到或匹配到多名角色，请用角色 GUID 指定要导出的角色。")
        raise ValueError("本地数据库中尚无角色数据，请先同步游戏存档（ForeverTale.lua）。")

    ov = analytics.get_character_overview(char_guid)
    zones = analytics.get_zone_footprint(char_guid)
    nem = analytics.get_nemesis_and_kills(char_guid, top_n=50)
    legacy = analytics.get_legacy_progress(char_guid=char_guid)

    with get_connection(db_path) as conn:
        level_rows = conn.execute(
            """
            SELECT level, reached_at, level_played_sec, total_played_sec, zone_name, subzone_name, trigger_source
            FROM level_history
            WHERE char_guid = ?
            ORDER BY level ASC
            """,
            (char_guid,),
        ).fetchall()

        gold_rows = conn.execute(
            """
            SELECT source_id, recorded_at, level, category, zone_name, delta_copper, balance_copper, balance_known
            FROM gold_ledger
            WHERE char_guid = ? AND source_id > -20000000
            ORDER BY recorded_at DESC
            """,
            (char_guid,),
        ).fetchall()

        flight_rows = conn.execute(
            """
            SELECT started_at, level, from_zone, from_subzone, to_zone, to_subzone, duration_sec, cost_copper
            FROM flight_records
            WHERE char_guid = ?
            ORDER BY started_at DESC
            """,
            (char_guid,),
        ).fetchall()

        milestone_rows = conn.execute(
            """
            SELECT occurred_at, level, milestone_type, zone_name, subzone_name, title
            FROM milestones
            WHERE char_guid = ?
            ORDER BY occurred_at DESC
            """,
            (char_guid,),
        ).fetchall()

        quest_rows = conn.execute(
            """
            SELECT turned_in_at, level, quest_id, quest_title, zone_name, xp_reward, copper_reward
            FROM quest_events
            WHERE char_guid = ?
            ORDER BY turned_in_at DESC
            """,
            (char_guid,),
        ).fetchall()

        legacy_rows = conn.execute(
            """
            SELECT achievement_id, name, cat_name, completed, cur_val, max_val, pct, missing_json
            FROM legacy_challenges
            WHERE char_guid = ?
            ORDER BY completed DESC, pct DESC, name ASC
            """,
            (char_guid,),
        ).fetchall()

        armory_cat_rows = conn.execute(
            """
            SELECT cat_id, name, is_weapon, collected, total, pct
            FROM armory_categories
            WHERE char_guid = ?
            ORDER BY is_weapon DESC, collected DESC, total DESC
            """,
            (char_guid,),
        ).fetchall()

        gear_cat_rows = conn.execute(
            """
            SELECT item_id, name, quality, item_level, slot_name, equip_type, is_weapon,
                   first_level, min_level, max_level, first_zone, equipped_sec, kills_with, first_seen_at
            FROM gear_catalog
            WHERE char_guid = ?
            ORDER BY equipped_sec DESC, quality DESC
            """,
            (char_guid,),
        ).fetchall()

        gear_hist_rows = conn.execute(
            """
            SELECT occurred_at, level, zone_name, slot_name, name, quality, equip_type, prev_name, prev_sec, unequipped
            FROM gear_history
            WHERE char_guid = ?
            ORDER BY occurred_at DESC
            """,
            (char_guid,),
        ).fetchall()

        sp_row = conn.execute(
            """
            SELECT completed_quests_total, lifetime_hk, pvp_rank_number, pvp_rank_name, profile_json
            FROM server_profile
            WHERE char_guid = ?
            """,
            (char_guid,),
        ).fetchone()

    c = ov["character"]
    k = ov["kpis"]
    prof = ov.get("adventurer_profile") or {"title": "艾泽拉斯旅人", "traits": []}
    fl_sum = ov.get("flight_summary") or {}
    leg_sum = legacy.get("summary") or {}

    wb = Workbook()

    # Sheet 1: 旅途总览
    ws_ov = wb.active
    ws_ov.title = "旅途总览"
    ov_rows: list[list[Any]] = [
        ["角色名称", c.get("name", ""), "服务器", c.get("realm", "")],
        ["职业 / 种族", f"{c.get('race') or ''} {c.get('class_name') or ''}".strip(), "阵营", c.get("faction", "")],
        ["当前等级", c.get("current_level", 1), "专属冒险画像", prof.get("title", "艾泽拉斯旅人")],
        ["累计游玩时长 (小时)", k.get("total_played_hours", 0), "踏足野外地图数", k.get("unique_zones", 0)],
        ["完成任务数", k.get("quest_count", 0), "累计击败敌手", k.get("total_kills", 0)],
        ["累计阵亡次数", k.get("total_deaths", 0), "当前金币资产 (G)", k.get("gold_balance", 0)],
        ["鸟点飞行次数", fl_sum.get("total_flights", 0), "累计空中时长 (分钟)", fl_sum.get("total_flight_minutes", 0)],
        [
            "已点亮传承数",
            leg_sum.get("completed_challenges", 0),
            "总传承项目数",
            leg_sum.get("total_challenges", 0),
        ],
        ["导出时间", datetime.now().strftime("%Y-%m-%d %H:%M:%S"), "数据来源", "ForeverTale 本地存档"],
    ]
    for key, (_, _, label) in career_stats.METRICS.items():
        src = ov["kpi_sources"][key]
        ov_rows.append([
            f"{label}统计来源", career_stats.SOURCE_LABELS[src["source"]],
            "官方读取时间 (UTC)", _fmt_iso(src["verified_at"]) if src["verified_at"] else "—",
        ])
    for idx, tr in enumerate(prof.get("traits") or [], start=1):
        ov_rows.append([f"冒险标签 #{idx}", tr.get("tag", ""), "说明", tr.get("desc", "")])
    _style_table_sheet(ws_ov, ["指标项", "数值 / 内容", "关联项", "数值 / 说明"], ov_rows, [22, 26, 22, 34])

    # Sheet 2: 野外足迹 (Capital cities excluded & deduplicated per map)
    ws_zones = wb.create_sheet("野外足迹")
    zone_rows_out = [
        [
            idx,
            z["zone_name"],
            z["hours"],
            round((z["seconds"] or 0) / 60.0, 1),
            z["level_band"],
            _fmt_iso(z.get("first_visited")),
            z["quests"],
            z["deaths"],
        ]
        for idx, z in enumerate(zones.get("zones") or [], start=1)
    ]
    _style_table_sheet(
        ws_zones,
        ["排名", "野外地图", "停留时长(小时)", "停留时长(分钟)", "活跃等级段", "首次踏足时间", "完成任务数", "阵亡次数"],
        zone_rows_out,
    )

    # Sheet 3: 升级编年史
    ws_lv = wb.create_sheet("升级编年史")
    lv_rows_out = [
        [
            r["level"],
            _fmt_iso(r["reached_at"]),
            round((r["level_played_sec"] or 0) / 3600.0, 2),
            round((r["level_played_sec"] or 0) / 60.0, 1),
            round((r["total_played_sec"] or 0) / 3600.0, 2),
            r["zone_name"] or "",
            r["subzone_name"] or "",
            r["trigger_source"] or "",
        ]
        for r in level_rows
    ]
    _style_table_sheet(
        ws_lv,
        ["等级", "达成时间", "本级耗时(小时)", "本级耗时(分钟)", "累计总时长(小时)", "升级地图", "子区域", "临门一脚来源"],
        lv_rows_out,
    )

    # Sheet 4: 财富明细
    ws_gold = wb.create_sheet("财富明细")
    gold_rows_out = [
        [
            _fmt_iso(r["recorded_at"]) if r["source_id"] > 0 else "历史汇总",
            (r["level"] or None) if r["source_id"] > 0 else None,
            GOLD_CAT_LABELS.get(r["category"] or "other", r["category"] or "其他收支"),
            r["zone_name"] or "",
            _copper_to_gold(r["delta_copper"]),
            _copper_to_gold(r["balance_copper"]) if r["balance_known"] else None,
        ]
        for r in gold_rows
    ]
    _style_table_sheet(
        ws_gold,
        ["记录时间", "等级", "收支分类", "所在地点", "收支变动(G)", "变动后余额(G)"],
        gold_rows_out,
    )

    # Sheet 5: 宿敌与战友
    ws_nem = wb.create_sheet("宿敌与战友")
    nem_rows_out: list[list[Any]] = []
    for n in nem.get("nemesis") or []:
        nem_rows_out.append([
            "宿敌",
            n["killer_name"],
            n["deaths_caused"],
            n["revenge_kills"],
            "已复仇" if n.get("avenged") else "未复仇",
            n.get("zones", ""),
        ])
    for cp in nem.get("companions") or []:
        nem_rows_out.append([
            "同行战友",
            cp["name"],
            cp["hours"],
            "-",
            cp.get("class_name", ""),
            "并肩时长(小时)",
        ])
    for h in nem.get("top_hunted") or []:
        nem_rows_out.append([
            "狩猎目标",
            h["npc_name"],
            h["total_kills"],
            "-",
            h.get("npc_rank", "normal"),
            "累计击败次数",
        ])
    _style_table_sheet(
        ws_nem,
        ["档案类型", "名称", "主数值(阵亡/小时/击杀)", "反杀次数", "状态/职业/级别", "区域/备注"],
        nem_rows_out,
    )

    # Sheet 6: 鸟点航旅
    ws_fl = wb.create_sheet("鸟点航旅")
    fl_rows_out = [
        [
            _fmt_iso(r["started_at"]),
            r["level"],
            r["from_subzone"] or r["from_zone"] or "",
            r["to_subzone"] or r["to_zone"] or "",
            round((r["duration_sec"] or 0) / 60.0, 2),
            _copper_to_gold(r["cost_copper"]),
        ]
        for r in flight_rows
    ]
    _style_table_sheet(
        ws_fl,
        ["起飞时间", "等级", "起点", "终点", "空中时长(分钟)", "车费(G)"],
        fl_rows_out,
    )

    # Sheet 7: 随笔与高光
    ws_ms = wb.create_sheet("随笔与高光")
    ms_rows_out = [
        [
            _fmt_iso(r["occurred_at"]),
            r["level"],
            MILESTONE_LABELS.get(r["milestone_type"] or "", r["milestone_type"] or "记录"),
            r["zone_name"] or "",
            r["subzone_name"] or "",
            r["title"] or "",
        ]
        for r in milestone_rows
    ]
    _style_table_sheet(
        ws_ms,
        ["记录时间", "等级", "类型", "地图", "子区域", "内容 / 标题"],
        ms_rows_out,
    )

    # Sheet 8: 任务明细
    ws_q = wb.create_sheet("任务明细")
    q_rows_out = [
        [
            _fmt_iso(r["turned_in_at"]),
            r["level"],
            r["quest_id"],
            r["quest_title"] or "",
            r["zone_name"] or "",
            r["xp_reward"] or 0,
            _copper_to_gold(r["copper_reward"]),
        ]
        for r in quest_rows
    ]
    _style_table_sheet(
        ws_q,
        ["交任务时间", "等级", "任务ID", "任务名称", "地点", "奖励经验", "奖励金币(G)"],
        q_rows_out,
    )

    # Sheet 9: 传承档案
    ws_leg = wb.create_sheet("传承档案")
    import json

    leg_rows_out: list[list[Any]] = []
    for r in legacy_rows:
        try:
            miss = json.loads(r["missing_json"] or "[]")
        except Exception:  # noqa: BLE001
            miss = []
        leg_rows_out.append([
            r["achievement_id"],
            r["name"],
            r["cat_name"] or "",
            "已完成" if r["completed"] else "进行中",
            r["cur_val"] or 0,
            r["max_val"] or 0,
            f"{r['pct'] or 0}%",
            "、".join(miss[:8]),
        ])
    _style_table_sheet(
        ws_leg,
        ["传承ID", "传承名称", "分类", "状态", "当前进度", "总计", "完成率", "尚缺子项(前8项)"],
        leg_rows_out,
    )

    # Sheet 10: 兵器谱图鉴
    ws_arm = wb.create_sheet("兵器谱图鉴")
    arm_rows_out = [
        [
            r["cat_id"],
            r["name"],
            "武器" if r["is_weapon"] else "护甲",
            r["collected"],
            r["total"],
            f"{r['pct']}%",
        ]
        for r in armory_cat_rows
    ]
    _style_table_sheet(
        ws_arm,
        ["分类ID", "装备分类", "大类", "已收录外观", "总外观数", "收集率"],
        arm_rows_out,
    )

    # Sheet 11: 装备寿命与换装
    quality_names = {0: "粗糙", 1: "普通", 2: "优秀(绿)", 3: "精良(蓝)", 4: "史诗(紫)", 5: "传说(橙)"}
    ws_gear = wb.create_sheet("装备寿命与换装")
    gear_rows_out: list[list[Any]] = []
    for r in gear_cat_rows:
        gear_rows_out.append([
            "传家宝寿命",
            r["name"],
            quality_names.get(r["quality"], "未知"),
            r["equip_type"] or r["slot_name"],
            f"Lv.{r['min_level']}-{r['max_level']}" if r["min_level"] and r["max_level"] else "未知",
            round((r["equipped_sec"] or 0) / 3600.0, 2),
            r["kills_with"] or 0,
            f"Lv.{r['first_level']} 入手于 {r['first_zone']}" if r["first_level"] else r["first_zone"],
        ])
    for h in gear_hist_rows:
        prev = f"替换 {h['prev_name']}（陪伴 {round((h['prev_sec'] or 0) / 60.0, 1)}m）" if h["prev_name"] else ""
        gear_rows_out.append([
            "卸下装备" if h["unequipped"] else "换装记录",
            h["prev_name"] if h["unequipped"] else h["name"],
            "-" if h["unequipped"] else quality_names.get(h["quality"], "未知"),
            h["equip_type"] or h["slot_name"],
            f"Lv.{h['level']}",
            "-",
            "-",
            f"{_fmt_iso(h['occurred_at'])} · {h['zone_name']} {'' if h['unequipped'] else prev}".strip(),
        ])
    _style_table_sheet(
        ws_gear,
        ["记录类型", "装备名称", "品质", "分类/栏位", "等级段", "陪伴时长(小时)", "并肩击败", "获取/换装详情"],
        gear_rows_out,
    )

    # Sheet 12: 声望与生涯档案
    ws_prof = wb.create_sheet("声望与生涯档案")
    prof_rows_out: list[list[Any]] = []
    if sp_row:
        try:
            sp_data = json.loads(sp_row["profile_json"] or "{}")
        except Exception:  # noqa: BLE001
            sp_data = {}
        prof_rows_out.append([
            "荣誉与任务",
            "任务完成标记（含隐藏任务）",
            sp_row["completed_quests_total"] or 0,
            f"终身荣誉击杀 {sp_row['lifetime_hk'] or 0} · 军衔 {sp_row['pvp_rank_name'] or '无军衔'}",
        ])
        cols = sp_data.get("collections") if isinstance(sp_data.get("collections"), dict) else {}
        for ck, clabel in (("mounts", "坐骑收藏"), ("pets", "小宠物收藏"), ("toys", "玩具箱收藏")):
            cd = cols.get(ck)
            if isinstance(cd, dict) and cd.get("available"):
                prof_rows_out.append(["战网藏品", clabel, f"{cd.get('collected', 0)} / {cd.get('total', 0)}", "随战网账号永久同步"])
        for pr in sp_data.get("professions") or []:
            if isinstance(pr, dict):
                r_cnt = pr.get("recipesKnown") or 0
                prof_rows_out.append([
                    "专业技能",
                    pr.get("name", ""),
                    f"{pr.get('rank', 0)} / {pr.get('maxRank', 75)}",
                    f"已掌握 {r_cnt} 张配方" if r_cnt > 0 else ("主专业" if pr.get("isPrimary") else "副专业"),
                ])
        for rep in sp_data.get("reputations") or []:
            if isinstance(rep, dict):
                prof_rows_out.append([
                    "阵营声望",
                    rep.get("name", ""),
                    f"{rep.get('standingLabel', '')} ({rep.get('pct', 0)}%)",
                    f"{rep.get('cur', 0)} / {rep.get('max', 1)}",
                ])
        for st in sp_data.get("statistics") or []:
            if isinstance(st, dict):
                prof_rows_out.append(["官方统计", st.get("name", ""), st.get("value", ""), st.get("category", "")])
    _style_table_sheet(
        ws_prof,
        ["分类", "项目名称", "当前数值 / 进度", "补充说明"],
        prof_rows_out,
        [16, 28, 22, 36],
    )

    # Sheet 13: PvP 三支柱战绩（野外击杀 / 战场对局 / 1v1 插旗）
    pvp_data = analytics.get_pvp_analytics(char_guid)
    ws_pvp = wb.create_sheet("PvP战绩")
    pvp_rows_out: list[list[Any]] = []
    for k in pvp_data.get("recent_world_kills") or []:
        pvp_rows_out.append([
            "野外击杀",
            _fmt_iso(k.get("occurred_at")),
            k.get("zone_name") or "",
            k.get("victim_name") or "",
            k.get("class_name") or k.get("class_token") or "",
            f"+{k.get('honor', 0)} 荣誉",
        ])
    for m in pvp_data.get("recent_matches") or []:
        res_txt = "胜利" if m.get("won") == 1 else ("失利" if m.get("won") == 0 else "未结算")
        pvp_rows_out.append([
            "战场对局",
            _fmt_iso(m.get("occurred_at")),
            m.get("name") or "",
            res_txt,
            f"击杀 {m.get('killing_blows', 0)} / 荣誉击杀 {m.get('honorable_kills', 0)} / 阵亡 {m.get('deaths', 0)}",
            f"+{m.get('honor', 0)} 荣誉",
        ])
    for d in pvp_data.get("recent_duels") or []:
        pvp_rows_out.append([
            "1v1 插旗",
            _fmt_iso(d.get("occurred_at")),
            d.get("zone_name") or "",
            d.get("opponent") or "",
            d.get("class_name") or d.get("class_token") or "",
            "胜" if d.get("won") == 1 else "负",
        ])
    _style_table_sheet(
        ws_pvp,
        ["类型", "时间", "地图 / 战场", "对手 / 赛果", "职业 / 战绩明细", "荣誉 / 胜负"],
        pvp_rows_out,
        [14, 20, 22, 20, 28, 16],
    )

    # Sheet 14 (optional when hunter pets exist): 猎人宠物编年史
    pets_stamps = analytics.get_pets_and_stamps(char_guid)
    pet_roster = (pets_stamps.get("pets") or {}).get("roster") or []
    if pet_roster:
        ws_pets = wb.create_sheet("猎人宠物")
        pet_rows_out = [
            [
                p.get("name") or "",
                p.get("family") or "",
                p.get("status") or "",
                p.get("level") or 1,
                p.get("active_hours") or 0,
                p.get("kills_together") or 0,
                p.get("boss_kills_together") or 0,
                p.get("tamed_zone") or "",
                p.get("note") or "",
            ]
            for p in pet_roster
        ]
        _style_table_sheet(
            ws_pets,
            ["宠物名", "家族", "状态", "等级", "陪伴(小时)", "同战击杀", "同战首领", "驯服地点", "备注"],
            pet_rows_out,
            [18, 14, 12, 10, 14, 12, 12, 20, 28],
        )

    stamp = datetime.now().strftime("%Y%m%d")
    safe_name = (c.get("name") or "Adventurer").replace("/", "_").replace("\\", "_")
    filename = f"ForeverTale-{safe_name}-Lv{c.get('current_level', 1)}-{stamp}.xlsx"
    return filename, wb


def export_character_excel_bytes(
    db_path: Path | str = DEFAULT_DB_PATH,
    character: str | None = None,
) -> tuple[str, bytes]:
    """Return (filename, xlsx_bytes) suitable for HTTP file downloads."""
    filename, wb = build_character_workbook(db_path=db_path, character=character)
    buf = io.BytesIO()
    wb.save(buf)
    return filename, buf.getvalue()


def content_disposition_filename(filename: str) -> str:
    """RFC 5987 UTF-8 safe Content-Disposition header for Chinese filenames."""
    return f"attachment; filename=\"ForeverTale.xlsx\"; filename*=UTF-8''{quote(filename)}"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Sync local ForeverTale SavedVariables and export a multi-sheet Excel (.xlsx) workbook."
    )
    parser.add_argument("--db", type=Path, default=DEFAULT_DB_PATH, help="Path to local SQLite DB")
    parser.add_argument("--character", default=None, help="Character name or GUID (defaults to latest)")
    parser.add_argument("--output", "-o", type=Path, default=None, help="Output .xlsx file or directory")
    parser.add_argument("--no-sync", action="store_true", help="Skip scanning local WoW SavedVariables before export")
    args = parser.parse_args()

    init_db(args.db)
    if not args.no_sync:
        files = discover_saved_variables()
        for f in files:
            res = sync_lua_file(f, args.db)
            print(f"[ForeverTale] 已同步 {f.name}（{len(res)} 个角色）")

    filename, wb = build_character_workbook(db_path=args.db, character=args.character)
    if args.output is None:
        out_dir = Path.cwd() / "exports"
        out_dir.mkdir(parents=True, exist_ok=True)
        out_path = out_dir / filename
    elif args.output.is_dir() or args.output.suffix.lower() != ".xlsx":
        args.output.mkdir(parents=True, exist_ok=True)
        out_path = args.output / filename
    else:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        out_path = args.output

    wb.save(out_path)
    print(f"[ForeverTale] Excel 明细已生成：{out_path}")


if __name__ == "__main__":
    main()
