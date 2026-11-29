-- Azeroth Chronicle: Slash Commands (/ac, /chronicle)

local _, AC = ...

SLASH_AZEROTHCHRONICLE1 = "/ac"
SLASH_AZEROTHCHRONICLE2 = "/chronicle"

SlashCmdList["AZEROTHCHRONICLE"] = function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "" or cmd == "show" or cmd == "ui" then
        if AC.ToggleUI then
            AC.ToggleUI()
        end
    elseif cmd == "note" then
        if rest == "" then
            AC.Print("用法：|cFFFFD100/ac note 今天终于拿到第一匹坐骑！|r")
            return
        end
        AC.AddMilestone("custom_note", rest, { author = "player" }, false)
        AC.Print("已写入成长随笔：|cFFFFE8A3" .. rest .. "|r")
    elseif cmd == "stats" then
        local s = AC.db and AC.db.summary
        if not s then
            AC.Print("数据尚未初始化。")
            return
        end
        AC.Print(string.format(
            "Lv.%d | 累计游戏 %s | 本级耗时 %s | 击杀 %d | 死亡 %d | 任务 %d | 今日净收支 %s",
            UnitLevel("player") or s.currentLevel or 1,
            AC.FormatDuration(s.totalPlayedSec),
            AC.FormatDuration(s.levelPlayedSec),
            s.totalKills or 0,
            s.totalDeaths or 0,
            s.totalQuests or 0,
            AC.FormatMoney(AC.state.sessionGoldDelta)
        ))
    elseif cmd == "hud" then
        local sub = rest:lower()
        if sub == "" then
            if AC.CycleHUDMode then AC.CycleHUDMode(false) end
        elseif sub == "ribbon" or sub == "card" or sub == "off" then
            if AC.SetHUDMode then AC.SetHUDMode(sub) end
        elseif sub == "lock" then
            if AC.ToggleHUDLock then AC.ToggleHUDLock() end
        elseif sub == "fade" then
            if AC.ToggleHUDCombatFade then AC.ToggleHUDCombatFade() end
        else
            AC.Print("用法：|cFFFFD100/ac hud [ribbon|card|off|lock|fade]|r")
        end
    elseif cmd == "screenshot" then
        local cur = AzerothChronicleDB.settings.autoScreenshotOnLevelUp
        AzerothChronicleDB.settings.autoScreenshotOnLevelUp = not cur
        AC.Print("升级/首杀自动截屏已" .. (not cur and "|cFF4ADE80开启|r" or "|cFFF87171关闭|r"))
    elseif cmd == "help" then
        AC.Print("可用命令：")
        AC.Print("  |cFFFFD100/ac|r — 打开/关闭艾泽拉斯行纪主面板")
        AC.Print("  |cFFFFD100/ac hud [ribbon|card|off|lock|fade]|r — 切换常驻成长 HUD（成长条 / 迷你圆环块 / 隐藏 / 锁定 / 战斗淡出）")
        AC.Print("  |cFFFFD100/ac note <文字>|r — 记录一条绑定当前等级与地图的成长随笔")
        AC.Print("  |cFFFFD100/ac stats|r — 在聊天框查看快速汇总")
        AC.Print("  |cFFFFD100/ac screenshot|r — 开关升级/首杀自动截屏")
    else
        AC.Print("未知子命令，输入 |cFFFFD100/ac help|r 查看帮助。")
    end
end
