"""Standard MCP Server exposing ForeverTale (Azeroth Chronicle) local SQLite memories to AI Agents."""

from __future__ import annotations

import json
import os
from pathlib import Path
from typing import Any

try:
    from mcp.server.mcpserver import MCPServer as _MCPServer
except ImportError:  # pragma: no cover - fallback for mcp<2
    from mcp.server.fastmcp import FastMCP as _MCPServer

from .analytics import ChronicleAnalytics
from .db import DEFAULT_DB_PATH

DB_PATH = Path(
    os.environ.get("FOREVERTALE_DB")
    or os.environ.get("AZEROTH_CHRONICLE_DB")
    or str(DEFAULT_DB_PATH)
)

mcp = _MCPServer(
    "azeroth-chronicle",
    instructions=(
        "你是『ForeverTale · 艾泽拉斯史官』——玩家的魔兽世界无限服成长伴侣。"
        "请始终基于这些工具返回的本机 SQLite 真实数据作答，既有精准数据支撑，又有陪伴感与史诗温度。"
        "绝不编造数据库中不存在的事件或数字。"
    ),
)


def _analytics() -> ChronicleAnalytics:
    return ChronicleAnalytics(DB_PATH)


def _resolve_or_error(analytics: ChronicleAnalytics, character: str | None) -> tuple[str | None, str | None]:
    guid = analytics.resolve_char_guid(character)
    if not guid:
        if character and analytics.list_characters():
            return None, json.dumps(
                {"error": "角色未找到或匹配到多名角色，请用 list_characters 查询后指定 char_guid。"},
                ensure_ascii=False,
            )
        return None, json.dumps(
            {"error": "本地数据库中尚无角色数据，请先同步 ForeverTale.lua（兼容旧版 AzerothChronicle.lua）或运行 azeroth-sync --seed-demo。"},
            ensure_ascii=False,
        )
    return guid, None


@mcp.tool()
def list_characters() -> str:
    """列出本地已记录的所有魔兽世界角色及概要信息。"""
    return json.dumps(_analytics().list_characters(), ensure_ascii=False, indent=2)


@mcp.tool()
def get_character_overview(character: str | None = None) -> str:
    """获取角色成长总览：总时长、任务数、踏足地图、净资产、升级曲线、TOP地图、最大宿敌、黄金搭档与近期里程碑。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_character_overview(guid), ensure_ascii=False, indent=2)


@mcp.tool()
def get_level_journey(from_level: int = 1, to_level: int = 60, character: str | None = None) -> str:
    """回顾指定等级段（例如 30 到 40 级）的完整成长旅程：耗时、跨越天数、核心地图占比、任务数、金币收支、击杀、阵亡与里程碑。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_level_journey(guid, from_level, to_level), ensure_ascii=False, indent=2)


@mcp.tool()
def get_zone_footprint(zone_name: str | None = None, character: str | None = None) -> str:
    """查询艾泽拉斯地图停留排行；如果传入 zone_name（如“荆棘谷”），返回该地图的深度足迹、任务与阵亡明细。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_zone_footprint(guid, zone_name), ensure_ascii=False, indent=2)


@mcp.tool()
def get_nemesis_and_kills(top_n: int = 10, character: str | None = None) -> str:
    """查询最大宿敌榜（杀你次数最多的怪物及是否复仇反杀）、击杀榜以及并肩作战最多的黄金搭档队友。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_nemesis_and_kills(guid, top_n), ensure_ascii=False, indent=2)


@mcp.tool()
def get_gold_analytics(character: str | None = None) -> str:
    """查询财富编年史：按来源分类的金币收支、随等级变化的净资产曲线、最大单笔开销与赚得最多的一天。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_gold_analytics(guid), ensure_ascii=False, indent=2)


@mcp.tool()
def get_milestones(
    milestone_type: str | None = None,
    from_level: int | None = None,
    to_level: int | None = None,
    character: str | None = None,
) -> str:
    """检索成长里程碑、首杀、首匹坐骑纪念及玩家通过 /ft note（或 /ac note）留下的冒险随笔。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(
        an.get_milestones(guid, milestone_type, from_level, to_level),
        ensure_ascii=False,
        indent=2,
    )


@mcp.tool()
def get_flight_analytics(top_n: int = 10, character: str | None = None) -> str:
    """查询艾泽拉斯航旅统计：累计乘坐鸟点飞行次数、空中累计时长、机票花费、最长单次航程与最常飞黄金航线。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_flight_analytics(guid, top_n), ensure_ascii=False, indent=2)


@mcp.tool()
def get_legacy_progress(
    category: str | None = None,
    only_near_complete: bool = False,
    character: str | None = None,
) -> str:
    """查询无限服独有的「传承挑战 & 探索进度」：全战网多角色传承家族谱、最接近拿点的冲刺清单（含未点亮子区域名称）以及各角色解锁历史。"""
    an = _analytics()
    guid, error = _resolve_or_error(an, character)
    if error:
        return error
    return json.dumps(
        an.get_legacy_progress(char_guid=guid, category=category, only_near_complete=only_near_complete),
        ensure_ascii=False,
        indent=2,
    )


@mcp.tool()
def get_pvp_analytics(character: str | None = None) -> str:
    """查询三支柱 PvP 战报：生涯荣誉击杀与军衔、野外击杀与职业分布/热点地图、战场对局胜率与明细、1v1 插旗战绩。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_pvp_analytics(guid), ensure_ascii=False, indent=2)


@mcp.tool()
def get_pets_and_stamps(character: str | None = None) -> str:
    """查询猎人宠物编年史（兽栏、陪伴时长、同战击杀与退役纪念）及 66 枚火漆印章解锁星级与佩戴槽位。"""
    an = _analytics()
    guid, err = _resolve_or_error(an, character)
    if err or not guid:
        return err or "{}"
    return json.dumps(an.get_pets_and_stamps(guid), ensure_ascii=False, indent=2)


@mcp.tool()
def query_chronicle_sql(sql: str) -> str:
    """执行只读 SQLite SELECT 查询以回答任意自定义问题（仅允许只读 SELECT/WITH，表包括 characters, sessions, level_history, zone_sessions, quest_events, combat_stats, death_records, gold_ledger, milestones, party_companions, flight_records, legacy_challenges, legacy_unlocks, pvp_kills, pvp_matches, pvp_duels, hunter_pets, stamp_progress）。"""
    an = _analytics()
    try:
        res: dict[str, Any] = an.query_readonly_sql(sql)
        return json.dumps(res, ensure_ascii=False, indent=2)
    except Exception as exc:  # noqa: BLE001
        return json.dumps({"error": str(exc)}, ensure_ascii=False)


def main() -> None:
    mcp.run(transport="stdio")


if __name__ == "__main__":
    main()
