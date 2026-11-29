-- Azeroth Chronicle: Slash Commands (/ac, /chronicle) — v0.3.0

local _, AC = ...

SLASH_AZEROTHCHRONICLE1 = "/ac"
SLASH_AZEROTHCHRONICLE2 = "/chronicle"

SlashCmdList["AZEROTHCHRONICLE"] = function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "" or cmd == "show" or cmd == "ui" then
        if AC.ToggleUI then AC.ToggleUI() end
    elseif cmd == "legacy" or cmd == "heritage" then
        if AC.OpenTab then AC.OpenTab("legacy") end
    elseif cmd == "poster" or cmd == "card" then
        if AC.ShowPoster then AC.ShowPoster() end
    elseif cmd == "config" or cmd == "settings" or cmd == "opt" then
        if AC.OpenSettings then AC.OpenSettings() end
    elseif cmd == "note" then
        if rest == "" then
            if AC.OpenQuickNoteDialog then AC.OpenQuickNoteDialog() end
            return
        end
        AC.AddMilestone("custom_note", rest, { author = "player" }, false)
        AC.Print("已写入成长随笔：|cFFFFE8A3" .. rest .. "|r")
    elseif cmd == "hud" then
        local sub = rest:lower()
        if sub == "" then
            if AC.ToggleHUD then AC.ToggleHUD() end
        elseif sub == "on" or sub == "card" or sub == "off" then
            if AC.SetHUDMode then AC.SetHUDMode(sub) end
        elseif sub == "lock" then
            if AC.ToggleHUDLock then AC.ToggleHUDLock() end
        elseif sub == "fade" then
            if AC.ToggleHUDCombatFade then AC.ToggleHUDCombatFade() end
        else
            AC.Print("用法：|cFFFFD100/ac hud [on|off|lock|fade]|r")
        end
    elseif cmd == "alert" then
        local map = {
            ceremony = { key = "alertCeremony",     label = "Tier 1 升级/首杀仪式确认框" },
            banner   = { key = "alertBanner",       label = "Tier 2 重要事件横幅" },
            pill     = { key = "alertPill",         label = "Tier 3 轻量微气泡" },
            explore  = { key = "alertExploreRadar", label = "顺路探索雷达提醒" },
            sound    = { key = "alertSound",        label = "仪式轻量提示音" },
        }
        local target = map[rest:lower()]
        if not target then
            AC.Print("用法：|cFFFFD100/ac alert [ceremony|banner|pill|explore|sound]|r")
            return
        end
        local nextVal = not AC.GetSetting(target.key)
        AC.SetSetting(target.key, nextVal)
        AC.Print(target.label .. "已" .. (nextVal and "|cFF4ADE80开启|r" or "|cFFF87171关闭|r"))
    elseif cmd == "test" then
        if AC.Alerts then
            AC.Alerts.RunTest(rest)
        end
    elseif cmd == "perf" then
        local st = AC.GetPerformanceStats()
        AC.Print(string.format(
            "性能自检：内存 %.1f KB | 事件 %d | HUD 刷新 %d | 存档条目 %d | CLEU：已禁用（0 战斗开销）",
            st.memKB, st.events, st.hudRefreshes, st.storedRows
        ))
    elseif cmd == "prune" then
        local n = AC.PruneSavedVariables(120)
        AC.Print(string.format("SavedVariables 瘦身完成：清理了 %d 条旧流水（汇总/升级史/里程碑完整保留；本机 SQLite 历史不受影响）。", n))
    elseif cmd == "stats" then
        local s = AC.db and AC.db.summary
        if not s then
            AC.Print("数据尚未初始化。")
            return
        end
        local totalPlayed, levelPlayed = AC.GetLivePlayedSeconds()
        AC.Print(string.format(
            "Lv.%d | 累计 %s | 本级 %s | 经验击杀 %d | 阵亡 %d | 任务 %d | 今日净增 %s",
            AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), s.currentLevel or 1),
            AC.FormatDuration(totalPlayed),
            AC.FormatDuration(levelPlayed),
            s.totalKills or 0,
            s.totalDeaths or 0,
            s.totalQuests or 0,
            AC.FormatSignedMoney(AC.state.sessionGoldDelta)
        ))
    elseif cmd == "screenshot" then
        local cur = AC.GetSetting("autoScreenshotOnLevelUp")
        AC.SetSetting("autoScreenshotOnLevelUp", not cur)
        AC.Print("升级/首杀自动截屏已" .. (not cur and "|cFF4ADE80开启|r" or "|cFFF87171关闭|r"))
    elseif cmd == "help" then
        AC.Print("可用命令（v" .. AC.VERSION .. "）：")
        AC.Print("  |cFFFFD100/ac|r / |cFFFFD100/ac legacy|r / |cFFFFD100/ac poster|r — 工作台主面板 / 传承家族谱 / 史诗战报卡片")
        AC.Print("  |cFFFFD100/ac config|r — 打开暴雪原生插件设置页")
        AC.Print("  |cFFFFD100/ac hud [on|off|lock|fade]|r — 开关迷你圆环伴侣块 / 锁定 / 战斗淡出")
        AC.Print("  |cFFFFD100/ac alert [ceremony|banner|pill|explore|sound]|r — 独立开关三级伴侣提醒与探索雷达")
        AC.Print("  |cFFFFD100/ac test [levelup|boss|banner|pill]|r — 一键预览仪式弹窗与事件提醒")
        AC.Print("  |cFFFFD100/ac note [文字]|r — 记录成长随笔（不带文字弹窗输入）")
        AC.Print("  |cFFFFD100/ac perf|r / |cFFFFD100/ac prune|r — 内存性能自检 / 存档瘦身")
    else
        AC.Print("未知子命令，输入 |cFFFFD100/ac help|r 查看帮助。")
    end
end
