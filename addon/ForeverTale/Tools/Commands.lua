-- ForeverTale: Slash Commands (/ft, /forevertale, /ac) — v0.8.0

local _, AC = ...
local L = AC.L

SLASH_FOREVERTALE1 = "/ft"
SLASH_FOREVERTALE2 = "/forevertale"
SLASH_FOREVERTALE3 = "/ac"
SLASH_FOREVERTALE4 = "/chronicle"

local prunePreview
local function ConfirmPrune(plan)
    local current = AC.GetPrunePlan(plan and plan.keep)
    if not current or not plan or plan ~= prunePreview or plan.charKey ~= current.charKey
        or plan.expires < AC.Now() or plan.goldLedger ~= current.goldLedger
        or plan.zoneSessions ~= current.zoneSessions or plan.questEvents ~= current.questEvents
        or plan.sessions ~= current.sessions then
        AC.Print(L["请先用 /ft prune 重新预览当前角色的清理范围。"])
        return
    end
    prunePreview = nil
    local n = AC.PruneSavedVariables(plan.keep)
    AC.Print(string.format(L["已清理 %d 条历史流水，汇总统计、里程碑与随笔完整保留。"], n))
    if AC.RefreshUI then AC.RefreshUI() end
end

function AC.PreviewPrune(keep, useDialog)
    local plan = AC.GetPrunePlan(keep)
    prunePreview = nil
    if not plan or plan.total == 0 then
        AC.Print(L["没有需要清理的旧明细。"])
        return
    end
    plan.expires = AC.Now() + 60
    prunePreview = plan
    local prompt = string.format(L["%s · 每类保留最近 %d 条。将汇总金币 %d 条、地图 %d 条、会话 %d 条，删除任务明细 %d 条。操作不可撤销，请先备份。"],
        AC.db.meta.name, plan.keep, plan.goldLedger, plan.zoneSessions, plan.sessions, plan.questEvents)
    if useDialog and StaticPopupDialogs and type(StaticPopup_Show) == "function" then
        StaticPopupDialogs.FOREVERTALE_PRUNE = {
            text = "%s", button1 = L["确认清理"], button2 = CANCEL or L["取消"],
            OnAccept = function(_, data) ConfirmPrune(data) end,
            OnCancel = function(_, data) if prunePreview == data then prunePreview = nil end end,
            timeout = 60, whileDead = true, hideOnEscape = true,
        }
        if StaticPopup_Show("FOREVERTALE_PRUNE", prompt, nil, plan) then return end
    end
    AC.Print(prompt)
    AC.Print(L["60 秒内输入 /ft prune confirm 确认，或 /ft prune cancel 取消。"])
end

SlashCmdList["FOREVERTALE"] = function(msg)
    msg = (msg or ""):match("^%s*(.-)%s*$")
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    cmd = cmd and cmd:lower() or ""

    if cmd == "version" or cmd == "ver" then
        local ui = L["手账界面待打开"]
        if AC.IsUILoaded and AC.IsUILoaded() then
            ui = AC.SourceStatus and L["手账与来源页已加载"] or L["界面加载不完整，请重启游戏客户端。"]
        end
        AC.Print("v" .. AC.DISPLAY_VERSION .. "  ·  " .. (AC.storageError or ui))
        return
    end
    if AC.storageError then AC.Print(AC.storageError); return end
    if cmd == "" or cmd == "show" or cmd == "ui" then
        if AC.ToggleUI then AC.ToggleUI() end
    elseif cmd == "overview" or cmd == "home" then
        if AC.OpenTab then AC.OpenTab("overview") end
    elseif cmd == "journey" or cmd == "zones" or cmd == "flights" then
        if AC.OpenTab then AC.OpenTab("journey") end
    elseif cmd == "gold" or cmd == "wealth" then
        if AC.OpenTab then AC.OpenTab("gold") end
    elseif cmd == "armory" or cmd == "gear" or cmd == "weapons" then
        if AC.OpenTab then AC.OpenTab("armory", cmd == "weapons" and "lineage" or nil) end
    elseif cmd == "studio" or cmd == "dress" or cmd == "transmog" or cmd == "outfit" then
        if AC.OpenTab then AC.OpenTab("armory", "studio") end
    elseif cmd == "snap" or cmd == "snapshot" or cmd == "mirror" then
        local sub = rest and rest:lower() or ""
        if sub == "now" or sub == "capture" then
            if AC.LevelSnapshots and AC.LevelSnapshots.Capture then
                local s, captured = AC.LevelSnapshots.Capture(nil, "slash", false)
                if captured and s then
                    AC.Print(string.format(L["已保存 Lv.%d 装备快照（%d 件）。"], s.level, s.slotCount))
                    if AC.uiFrame and AC.uiFrame:IsShown() and AC.RefreshUI then AC.RefreshUI() end
                else
                    AC.Print(L["未完整读取装备，未保存新快照。请稍后再试。"])
                end
            end
        else
            local lv = tonumber(rest)
            if AC.OpenLevelSnapshotView then
                AC.OpenLevelSnapshotView(lv)
            elseif AC.OpenTab then
                AC.OpenTab("armory")
            end
        end
    elseif cmd == "pet" or cmd == "pets" or cmd == "hunterpet" or cmd == "stables" or cmd == "beastskills" then
        local sub = rest and rest:lower() or ""
        if sub == "tooltip" or sub == "tip" then
            local cur = AC.GetSetting("beastTooltipHint") ~= false
            AC.SetSetting("beastTooltipHint", not cur)
            AC.Print((not cur)
                and L["猎人野兽鼠标提示（技能抓捕与稀有图鉴）已|cFF4ADE80开启|r。"]
                or L["猎人野兽鼠标提示已|cFFF87171关闭|r。"])
        else
            local targetSub = "stables"
            if cmd == "beastskills" or sub == "skills" or sub == "skill" then
                targetSub = "skills"
            elseif sub == "codex" or sub == "rare" or sub == "rares" then
                targetSub = "codex"
            elseif sub == "families" or sub == "family" or sub == "wiki" then
                targetSub = "families"
            end
            if AC.OpenTab then AC.OpenTab("hunterpets", targetSub) end
        end
    elseif cmd == "stamps" or cmd == "stamp" or cmd == "seals" then
        if AC.OpenTab then AC.OpenTab("profile") end
    elseif cmd == "dmap" or cmd == "dungeonmap" then
        if AC.OpenTab then AC.OpenTab("dungeons", "dungeon_map") end
    elseif cmd == "bosses" or cmd == "boss" then
        if AC.OpenTab then AC.OpenTab("bosses") end
    elseif cmd == "guide" or cmd == "guides" or cmd == "quests" then
        local gTab = "quests"
        local sub = rest and rest:lower() or ""
        if sub == "gear" or sub == "weapon" or sub == "loot" then gTab = "gear"
        elseif sub == "heritage" or sub == "legacy" or sub == "ach" then gTab = "heritage" end
        if AC.OpenTab then AC.OpenTab("dungeons", "bosses") end
        if AC.Drill then AC.Drill.Push("adventure_guide", { tab = gTab }, L["冒险指引中心"]) end
    elseif cmd == "explore" then
        if AC.Navigator and AC.Navigator.StartExplorationChain then
            AC.Navigator.StartExplorationChain(rest ~= "" and rest or nil, { openMap = false })
        end
    elseif cmd == "find" or cmd == "search" or cmd == "qs" then
        if AC.QuickSearch and AC.QuickSearch.Open then
            AC.QuickSearch.Open(rest)
        end
    elseif cmd == "nav" then
        local firstTok, tail = rest:match("^(%S+)%s*(.-)$")
        local sub = firstTok and firstTok:lower() or ""
        local arg = (tail or ""):lower()
        if sub == "lines" or sub == "line" or sub == "route" then
            local cur = AC.GetSetting("navRouteLines") ~= false
            local nxt = (arg == "on" or arg == "1") and true or ((arg == "off" or arg == "0") and false or (not cur))
            AC.SetSetting("navRouteLines", nxt)
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
            AC.Print(nxt
                and L["大地图与小地图道路导航折线已|cFF4ADE80开启|r。"]
                or L["大地图与小地图道路导航折线已|cFFF87171关闭|r。"])
        elseif sub == "pins" or sub == "pin" or sub == "fog" then
            local cur = AC.GetSetting("navWorldPins") ~= false
            local nxt = (arg == "on" or arg == "1") and true or ((arg == "off" or arg == "0") and false or (not cur))
            AC.SetSetting("navWorldPins", nxt)
            if AC.Navigator and AC.Navigator.RefreshWorldMapPins then AC.Navigator.RefreshWorldMapPins() end
            AC.Print(nxt
                and L["大地图未探索点图钉标注已|cFF4ADE80开启|r。"]
                or L["大地图未探索点图钉标注已|cFFF87171关闭|r。"])
        elseif sub == "bridge" or sub == "polestar" or sub == "spf" then
            local cur = AC.GetSetting("navExternalBridge") ~= false
            local nxt = (arg == "on" or arg == "1") and true or ((arg == "off" or arg == "0") and false or (not cur))
            AC.SetSetting("navExternalBridge", nxt)
            if AC.Navigator and AC.Navigator.ReapplyActiveRoute then AC.Navigator.ReapplyActiveRoute() end
            AC.Print(nxt
                and L["外部地形寻路联动（Polestar / SPF）已|cFF4ADE80开启|r。"]
                or L["外部地形寻路联动已|cFFF87171关闭|r，将使用 ForeverTale 内置道路线。"])
        elseif sub == "clear" or sub == "off" or sub == "stop" then
            if AC.Navigator and AC.Navigator.ClearWaypoint then AC.Navigator.ClearWaypoint() end
        elseif sub == "status" then
            local linesOn = AC.GetSetting("navRouteLines") ~= false
            local pinsOn = AC.GetSetting("navWorldPins") ~= false
            local bridgeOn = AC.GetSetting("navExternalBridge") ~= false
            local _, _, extName = AC.Navigator and AC.Navigator.DetectExternalEngine and AC.Navigator.DetectExternalEngine() or nil
            local st = AC.RoadGraph and AC.RoadGraph.GetStats and AC.RoadGraph.GetStats() or {}
            local active = AC.Navigator and AC.Navigator.GetActiveNav and AC.Navigator.GetActiveNav() or nil
            AC.Print(string.format(L["导航状态：地图道路线 %s · 未探索图钉 %s · 外部联动 %s（检测到：%s）· 内置路网 %d 节点"],
                linesOn and "|cFF4ADE80ON|r" or "|cFF9CA3AFoff|r",
                pinsOn and "|cFF4ADE80ON|r" or "|cFF9CA3AFoff|r",
                bridgeOn and "|cFF4ADE80ON|r" or "|cFF9CA3AFoff|r",
                extName or L["无"],
                st.compiledNodes or 0))
            if active then
                AC.Print(string.format(L["  当前目标：|cFFF0CB7E%s|r（%s %.1f, %.1f · %s）"],
                    active.title or "", active.zoneKey or "", active.x or 50, active.y or 50,
                    active.externalBridge and ("Bridge: " .. active.externalBridge) or (active.isRoadRoute and L["道路规划中"] or L["直线指引"])))
            end
        elseif AC.Navigator and AC.Navigator.StartExplorationChain then
            AC.Navigator.StartExplorationChain(rest ~= "" and rest or nil, { openMap = false })
        end
    elseif cmd == "clearnav" or cmd == "unnav" then
        if AC.Navigator and AC.Navigator.ClearWaypoint then
            AC.Navigator.ClearWaypoint()
        end
    elseif cmd == "tooltip" or cmd == "tip" then
        local sub = rest and rest:lower() or ""
        local cur = AC.GetSetting("itemTooltipHistory") ~= false
        local nxt = (sub == "on" or sub == "1") and true or ((sub == "off" or sub == "0") and false or (not cur))
        AC.SetSetting("itemTooltipHistory", nxt)
        AC.Print(nxt and L["装备鼠标提示（获取时间与陪伴履历）已|cFF4ADE80开启|r。"] or L["装备鼠标提示已|cFFF87171关闭|r。"])
    elseif cmd == "rival" or cmd == "rivals" then
        if rest == "" then
            local hasHostilePlayer = (AC.Rivals and AC.Rivals.IsEnemyPlayerUnit and AC.Rivals.IsEnemyPlayerUnit("target", true)) == true
            if hasHostilePlayer and AC.Rivals then
                AC.Rivals.AddManual()
            elseif AC.OpenTab then
                AC.OpenTab("rivals")
            end
        else
            local firstTok, tail = rest:match("^(%S+)%s*(.-)$")
            local sub = firstTok and firstTok:lower() or ""
            if sub == "test" or sub == "preview" then
                if AC.Alerts then AC.Alerts.RunTest("rival") end
            elseif sub == "status" or sub == "debug" then
                if AC.Rivals and AC.Rivals.PrintDebugStatus then AC.Rivals.PrintDebugStatus() end
            elseif sub == "remove" or sub == "del" then
                if AC.Rivals and tail ~= "" then
                    if not AC.Rivals.Remove(tail) then
                        AC.Print(string.format(L["未在江湖恩怨录中找到：%s"], tail))
                    end
                else
                    AC.Print(L["用法：|cFFFFD100/ft rival remove <玩家名>|r"])
                end
            elseif sub == "add" then
                if tail == "" then
                    if AC.OpenAddRivalDialog then AC.OpenAddRivalDialog() end
                else
                    local rName, rNote = tail:match("^(%S+)%s*(.-)$")
                    if AC.Rivals then AC.Rivals.AddManual(rName, rNote) end
                end
            elseif sub == "open" or sub == "list" then
                if AC.OpenTab then AC.OpenTab("rivals") end
            else
                if AC.Rivals then AC.Rivals.AddManual(firstTok, tail) end
            end
        end
    elseif cmd == "pvp" or cmd == "nemesis" then
        if AC.OpenTab then AC.OpenTab("rivals") end
    elseif cmd == "ally" or cmd == "allies" or cmd == "companion" or cmd == "companions" or cmd == "party" or cmd == "teammates" then
        if rest == "" then
            if AC.OpenTab then AC.OpenTab("companions") end
        else
            local sub, tail = rest:match("^(%S+)%s*(.-)$")
            sub = sub and sub:lower() or ""
            if sub == "test" or sub == "preview" or sub == "reunion" then
                if AC.Companions and AC.Companions.PreviewReunion then
                    AC.Companions.PreviewReunion()
                end
            elseif sub == "note" and tail ~= "" then
                local aName, aNote = tail:match("^(%S+)%s*(.-)$")
                if aName and AC.Companions and AC.Companions.SetNote then
                    local ok, matched = AC.Companions.SetNote(aName, aNote)
                    if ok then
                        AC.Print(string.format(L["已更新战友「%s」备注。"], matched))
                    else
                        AC.Print(string.format(L["未在同行战友录中找到：%s"], aName))
                    end
                end
            else
                if AC.OpenTab then AC.OpenTab("companions") end
            end
        end
    elseif cmd == "profile" or cmd == "career" or cmd == "rep" then
        if AC.OpenTab then AC.OpenTab("profile") end
    elseif cmd == "legacy" or cmd == "heritage" or cmd == "catalog" then
        if AC.OpenTab then AC.OpenTab("catalog") end
    elseif cmd == "family" or cmd == "alts" then
        if AC.OpenTab then AC.OpenTab("family") end
    elseif cmd == "poster" or cmd == "card" then
        if AC.ShowPoster then AC.ShowPoster() end
    elseif cmd == "export" or cmd == "recap" then
        if AC.OpenExportDialog then AC.OpenExportDialog() end
    elseif cmd == "config" or cmd == "settings" or cmd == "opt" then
        if AC.OpenSettings then AC.OpenSettings() end
    elseif cmd == "changelog" or cmd == "log" or cmd == "whatsnew" or cmd == "updates" then
        if AC.ShowChangelog then
            AC.ShowChangelog(rest:lower() == "popup")
        end
    elseif cmd == "archive" then
        if AC.OpenTab then AC.OpenTab("overview") end
        if AC.Drill then AC.Drill.Push("chronicle_archive", {}, L["完整编年史档案"]) end
    elseif cmd == "sources" or cmd == "source" then
        AC.ShowSources()
    elseif cmd == "quiet" then
        local sub = rest:lower()
        if sub == "on" or sub == "off" or sub == "" then
            local enabled = sub == "on" or (sub == "" and not AC.GetSetting("quietMode"))
            AC.Alerts.SetQuietMode(enabled)
        elseif sub ~= "status" then
            AC.Print("/ft quiet [on|off|status]")
            return
        end
        AC.Print(AC.GetSetting("quietMode") and L["勿扰模式已开启，继续记录，暂停提醒、音效、自动留影和公会播报。"]
            or L["勿扰模式已关闭，已恢复原有偏好。"])
    elseif cmd == "audit" or cmd == "diag" or cmd == "inspect" then
        if AC.ShowAuditDialog then
            AC.ShowAuditDialog()
        elseif AC.RunClientAudit then
            AC.RunClientAudit()
        end
    elseif cmd == "goal" or cmd == "goals" then
        if rest == "" then
            if AC.OpenGoalDialog then AC.OpenGoalDialog() end
            return
        end
        local sub, arg2, arg3 = rest:match("^(%S+)%s*(%S*)%s*(.-)$")
        sub = sub and sub:lower() or ""
        if sub == "clear" or sub == "off" or sub == "cancel" then
            if AC.Goals then AC.Goals.ClearActive() end
        elseif sub == "toggle" or sub == "switch" then
            if AC.Goals then AC.Goals.ToggleHUDDisplay() end
        elseif AC.Goals and AC.Goals.SetGoal(sub, tonumber(arg2) or 0, arg3) then
            -- handled inside SetGoal
        else
            AC.Print(L["用法：|cFFFFD100/ft goal [gold|earn|boss|heritage|camp|mobs] <数值> [名称]|r 或 |cFFFFD100/ft goal [toggle|clear]|r"])
        end
    elseif cmd == "note" then
        if rest == "" then
            if AC.OpenQuickNoteDialog then AC.OpenQuickNoteDialog() end
            return
        end
        AC.AddMilestone("custom_note", rest, { author = "player" }, false)
        AC.Print(L["已写入旅途随笔：|cFFFFE8A3"] .. rest .. "|r")
    elseif cmd == "hud" then
        local firstTok, tail = rest:match("^(%S+)%s*(.-)$")
        local sub = firstTok and firstTok:lower() or ""
        if sub == "" then
            if AC.ToggleHUD then AC.ToggleHUD() end
        elseif sub == "on" or sub == "card" or sub == "off" then
            if AC.SetHUDMode then AC.SetHUDMode(sub) end
        elseif sub == "lock" then
            if AC.ToggleHUDLock then AC.ToggleHUDLock() end
        elseif sub == "fade" then
            if AC.ToggleHUDCombatFade then AC.ToggleHUDCombatFade() end
        elseif sub == "dynamic" or sub == "auto" or sub == "scene" then
            if AC.ToggleHUDDynamicMode then AC.ToggleHUDDynamicMode() end
        elseif sub == "summary" or sub == "recap" then
            if AC.ToggleHUDRunSummary then AC.ToggleHUDRunSummary() end
        elseif sub == "demo" or sub == "preview" then
            local modeArg = (tail or ""):match("^(%S+)") or ""
            if AC.LiveScene and AC.LiveScene.SetDemoMode then
                if modeArg == "" then
                    -- Cycle cleanly: party -> raid -> pvp -> taxi -> off
                    local order = { party = "raid", raid = "pvp", pvp = "taxi", taxi = "off" }
                    local cur = AC.LiveScene.GetDemoMode()
                    modeArg = cur and (order[cur] or "off") or "party"
                end
                if AC.LiveScene.SetDemoMode(modeArg) then
                    local active = AC.LiveScene.GetDemoMode()
                    if active then
                        AC.Print(string.format(L["HUD 场景预览已切换至 |cFFFFD100%s|r（输入 /ft hud demo off 恢复实时状态）。"], active))
                    else
                        AC.Print(L["HUD 场景预览已关闭，已恢复实时状态。"])
                    end
                else
                    AC.Print(L["用法：|cFFFFD100/ft hud demo [party|raid|pvp|taxi|off]|r"])
                end
            end
        else
            AC.Print(L["用法：|cFFFFD100/ft hud [on|off|lock|fade|dynamic|summary|demo]|r"])
        end
    elseif cmd == "minimap" or cmd == "mm" then
        local sub = rest and rest:lower() or ""
        if sub == "" then
            if AC.ToggleMinimapButton then AC.ToggleMinimapButton() end
        elseif sub == "on" or sub == "show" then
            if AC.SetMinimapButtonShown then AC.SetMinimapButtonShown(true) end
        elseif sub == "off" or sub == "hide" then
            if AC.SetMinimapButtonShown then AC.SetMinimapButtonShown(false) end
        elseif sub == "reset" then
            AC.SetSetting("minimapAngle", 220)
            if AC.SetMinimapButtonShown then AC.SetMinimapButtonShown(true) end
            AC.Print(L["小地图快捷按钮位置已重置到默认角度。"])
        else
            AC.Print(L["用法：|cFFFFD100/ft minimap [on|off|reset]|r"])
        end
    elseif cmd == "alert" then
        local map = {
            ceremony = { key = "alertCeremony",     label = L["升级/首杀纪念弹窗"] },
            banner   = { key = "alertBanner",       label = L["旅途高光与传承横幅"] },
            pill     = { key = "alertPill",         label = L["上线导览与顺路提示气泡"] },
            explore  = { key = "alertExploreRadar",     label = L["顺路探索提醒"] },
            rival    = { key = "alertRivalRadar",       label = L["宿敌现身全屏高亮预警"] },
            reunion  = { key = "alertCompanionReunion", label = L["故人重逢提醒"] },
            sound    = { key = "alertSound",            label = L["轻柔提示音"] },
        }
        local target = map[rest:lower()]
        if not target then
            AC.Print(L["用法：|cFFFFD100/ft alert [ceremony|banner|pill|explore|rival|reunion|sound]|r"])
            return
        end
        local nextVal = not AC.GetSetting(target.key)
        AC.SetSetting(target.key, nextVal)
        AC.Print(target.label .. L["已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
    elseif cmd == "sound" or cmd == "audio" then
        local sub = rest:lower()
        if sub == "on" then
            AC.SetSetting("alertSound", true)
            if AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save", { force = true }) end
            AC.Print(L["全局音效已|cFF4ADE80开启|r。"])
        elseif sub == "off" or sub == "mute" then
            AC.SetSetting("alertSound", false)
            AC.Print(L["全局音效已|cFFF87171静音|r。"])
        elseif sub == "test" or sub == "preview" then
            if AC.Audio and AC.Audio.PreviewCycle then AC.Audio.PreviewCycle() end
        elseif sub == "sfx" or sub == "master" or sub == "dialog" then
            if AC.Audio and AC.Audio.SetChannel then
                local ok, resolved = AC.Audio.SetChannel(sub)
                if ok then
                    AC.Audio.Play("ui_save", { force = true, channel = resolved })
                    AC.Print(string.format(L["音效通道已切换为 |cFFF0CB7E%s|r。"], resolved))
                end
            end
        elseif sub == "glory" or sub == "radar" or sub == "subtle" or sub == "ui" or sub == "combat" then
            local gMap = {
                glory  = { key = "soundGlory",      label = L["荣耀与成就音效"] },
                radar  = { key = "soundRadar",      label = L["雷达与安全音效"] },
                subtle = { key = "soundSubtle",     label = L["轻提示反馈音效"] },
                ui     = { key = "soundUI",         label = L["手账界面触感音效"] },
                combat = { key = "soundCombatMute", label = L["战斗中静默非紧急音效"] },
            }
            local t = gMap[sub]
            local nextVal = not (AC.GetSetting(t.key) == true)
            AC.SetSetting(t.key, nextVal)
            AC.Print(t.label .. L["已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
        elseif sub == "" then
            local nextVal = not (AC.GetSetting("alertSound") == true)
            AC.SetSetting("alertSound", nextVal)
            if nextVal and AC.Audio and AC.Audio.Play then AC.Audio.Play("ui_save", { force = true }) end
            AC.Print(L["全局音效已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171静音|r"]))
        else
            AC.Print(L["用法：|cFFFFD100/ft sound [on|off|test|sfx|master|dialog|glory|radar|subtle|ui|combat]|r"])
        end
    elseif cmd == "test" then
        if rest:lower() == "changelog" or rest:lower() == "whatsnew" then
            if AC.ShowChangelog then AC.ShowChangelog(true) end
        elseif AC.Alerts then
            AC.Alerts.RunTest(rest)
        end
    elseif cmd == "perf" then
        local st = AC.GetPerformanceStats()
        AC.Print(string.format(
            L["运行状态：占用 %.1f KB | 记录 %d 条 | 面板刷新 %d 次（轻量静默模式）"],
            st.memKB, st.storedRows, st.hudRefreshes
        ))
    elseif cmd == "prune" then
        local arg = rest:lower()
        if arg == "confirm" then
            ConfirmPrune(prunePreview)
        elseif arg == "cancel" then
            prunePreview = nil
            AC.Print(L["已取消清理。"])
        elseif arg == "" or (arg:match("^%d+$") and tonumber(arg) >= 1 and tonumber(arg) <= 100000) then
            AC.PreviewPrune(tonumber(arg) or 120)
        else
            AC.Print("/ft prune [1-100000|confirm|cancel]")
        end
    elseif cmd == "stats" then
        local ov = AC.Analytics and AC.Analytics.GetOverview and AC.Analytics.GetOverview(AC.charKey) or nil
        if not ov then
            AC.Print(L["旅途数据尚未初始化。"])
            return
        end
        AC.Print(string.format(
            L["Lv.%d | 累计 %s | 本级 %s | 击败 %d | 阵亡 %d | 任务 %d | 本次净收支 %s"],
            ov.level or 1,
            AC.FormatDuration(ov.totalPlayedSec or 0),
            AC.FormatDuration(ov.levelPlayedSec or 0),
            ov.totalKills or 0,
            ov.totalDeaths or 0,
            ov.totalQuests or 0,
            AC.FormatSignedMoney(AC.state.sessionGoldDelta)
        ))
    elseif cmd == "share" then
        if rest ~= "" and rest:lower() ~= "guild" and rest:lower() ~= "party" then
            AC.Print("/ft share [guild|party]")
            return
        end
        local ch = rest:lower() == "party" and "PARTY" or "GUILD"
        if AC.Alerts and AC.Alerts.ShareSummaryToChat then
            AC.Alerts.ShareSummaryToChat(ch)
        end
    elseif cmd == "announce" or cmd == "guild" then
        local sub = rest:lower()
        local nextVal
        if sub == "on" then nextVal = true
        elseif sub == "off" then nextVal = false
        elseif sub == "" then nextVal = not AC.GetSetting("guildAnnounce")
        elseif sub == "status" then nextVal = AC.GetSetting("guildAnnounce")
        else AC.Print("/ft announce [on|off|status]"); return
        end
        if sub ~= "status" then AC.SetSetting("guildAnnounce", nextVal) end
        AC.Print(L["公会高光自动播报已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
    elseif cmd == "screenshot" then
        local sub = rest:lower()
        local subMap = {
            level    = { key = "autoShotLevelUp",      label = L["升级瞬间"] },
            boss     = { key = "autoShotBossFirst",    label = L["副本尾王首杀"] },
            allboss  = { key = "autoShotBossAll",      label = L["副本全部首领击杀"] },
            pvp      = { key = "autoShotPvpFirstKill", label = L["野外首次击杀敌对玩家"] },
            revenge  = { key = "autoShotPvpRevenge",   label = L["野外复仇反杀宿敌"] },
            heritage = { key = "autoShotHeritage",     label = L["传承成就与地图制霸"] },
        }
        if sub == "status" then
            local master = AC.GetSetting("autoScreenshot") == true
            local function flag(k) return AC.GetSetting(k) == true and "|cFF4ADE80ON|r" or "|cFF9CA3AFoff|r" end
            AC.Print(string.format(L["自动截图总开关：%s（输入 /ft config 可在设置面板勾选）"],
                master and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
            AC.Print(string.format(L["  升级:%s · 尾王首杀:%s · 全部首领:%s · 野外首杀PvP:%s · 野外复仇:%s · 传承:%s"],
                flag("autoShotLevelUp"), flag("autoShotBossFirst"), flag("autoShotBossAll"),
                flag("autoShotPvpFirstKill"), flag("autoShotPvpRevenge"), flag("autoShotHeritage")))
        elseif subMap[sub] then
            local entry = subMap[sub]
            local nextVal = not (AC.GetSetting(entry.key) == true)
            AC.SetSetting(entry.key, nextVal)
            AC.Print(string.format(L["自动截图项「%s」已%s"], entry.label,
                nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"]))
        else
            local nextVal
            if sub == "on" then nextVal = true
            elseif sub == "off" then nextVal = false
            else nextVal = not (AC.GetSetting("autoScreenshot") == true)
            end
            AC.SetSetting("autoScreenshot", nextVal)
            AC.Print(L["关键时刻自动截图已"] .. (nextVal and L["|cFF4ADE80开启|r"] or L["|cFFF87171关闭|r"])
                .. (nextVal and L["（保存于 Screenshots 目录 · 输入 /ft config 可自定义事件）"] or ""))
        end
    elseif cmd == "feedback" or cmd == "suggest" or cmd == "bug" or cmd == "links" or cmd == "curseforge" or cmd == "nga" then
        if AC.ShowFeedbackDialog then
            AC.ShowFeedbackDialog()
        end
    elseif cmd == "deathmap" or cmd == "deaths" or cmd == "heatmap" then
        if AC.OpenDeathHeatmap then
            AC.OpenDeathHeatmap(rest ~= "" and rest or nil)
        else
            AC.OpenTab("journey")
        end
    elseif cmd == "lang" or cmd == "language" then
        local sub = rest:lower()
        if sub == "cn" or sub == "zhcn" or sub == "zh_cn" or sub == "zhtw" or sub == "中文" then
            sub = "zh"
        elseif sub == "enus" or sub == "en_us" or sub == "eng" or sub == "english" then
            sub = "en"
        end
        local modeLabels = { auto = L["自动"], zh = L["简体中文"], en = L["English"] }
        if sub == "auto" or sub == "zh" or sub == "en" then
            if AC.SetLocaleOverride then
                AC.SetLocaleOverride(sub)
            end
            AC.Print(string.format(L["语言已切换为 %s（部分静态标签 /reload 后完全刷新）。"], modeLabels[sub] or sub))
        else
            local curMode = AC.GetLocaleMode and AC.GetLocaleMode() or "auto"
            AC.Print(string.format(L["用法：|cFFFFD100/ft lang [auto|zh|en]|r（当前：%s）"], modeLabels[curMode] or curMode))
        end
    elseif cmd == "help" then
        AC.Print(L["  |cFFFFD100/ft version|r 查看实际运行版本与界面加载状态"])
        AC.Print(L["  |cFFFFD100/ft archive|r 检索编年史、编辑随笔与置顶金句"])
        AC.Print(L["  |cFFFFD100/ft sources|r 查看数据来源与刷新时间  ·  |cFFFFD100/ft quiet [on|off]|r 勿扰模式"])
        AC.Print(L["ForeverTale可用命令（v"] .. AC.DISPLAY_VERSION .. L["，兼容 /ac）："])
        AC.Print(L["  |cFFFFD100/ft|r — 打开 / 关闭旅行手账主面板"])
        AC.Print(L["  |cFFFFD100/ft poster|r / |cFFFFD100/ft export|r — 生成旅行手账卡片 / 导出文字日志"])
        AC.Print(L["  |cFFFFD100/ft share [guild|party]|r / |cFFFFD100/ft announce|r — 一键晒数据到公会 / 开关自动播报"])
        AC.Print(L["  |cFFFFD100/ft note [文字]|r — 随手写一句旅途随笔（不带文字弹窗输入）"])
        AC.Print(L["  |cFFFFD100/ft goal [gold 100 买小马|toggle|clear]|r — 设定个人小目标并钉到 HUD"])
        AC.Print(L["  |cFFFFD100/ft rival [<玩家名> [备注]|test]|r — 江湖恩怨录（敌对玩家宿敌 + 现身全屏预警）"])
        AC.Print(L["  |cFFFFD100/ft snap [等级|now]|r — 打开「时光试衣镜」查看任意等级 3D 全身装备快照"])
        AC.Print(L["  |cFFFFD100/ft studio|r — 打开「幻化试衣间」自由换装搜索、套装一键试衣与保存方案"])
        AC.Print(L["  |cFFFFD100/ft pet [stables|codex|skills|families|tooltip]|r — 猎人专属宠物图谱与野兽技能提示"])
        AC.Print(L["  |cFFFFD100/ft stamps|r — 打开艾泽拉斯火漆印章典藏簿与酒馆/通缉令"])
        AC.Print(L["  |cFFFFD100/ft deathmap|r — 打开「山河行纪 · 死亡修罗场」热力图与单图精确坐标"])
        AC.Print(L["  |cFFFFD100/ft find [关键词]|r / |cFFFFD100/ft search|r — 打开全局快速检索面板（支持直接导航）"])
        AC.Print(L["  |cFFFFD100/ft nav [lines|pins|bridge|status|clear]|r — 道路线 / 大地图未探索图钉 / 外部寻路开关"])
        AC.Print(L["  |cFFFFD100/ft feedback|r — 打开反馈建议与社区链接弹窗（CurseForge / GitHub）"])
        AC.Print(L["  |cFFFFD100/ft allies [note <玩家名> <备注>|test]|r — 同行战友录（副本队友档案 + 故人重逢提醒）"])
        AC.Print("  |cFFFFD100/ft journey|r / |cFFFFD100/ft gold|r / |cFFFFD100/ft armory|r / |cFFFFD100/ft profile|r / |cFFFFD100/ft bosses|r / |cFFFFD100/ft legacy|r")
        AC.Print(L["  |cFFFFD100/ft hud [on|off|lock|fade|dynamic|demo]|r — 屏幕小卡片开关 / 锁定 / 场景切换 / 主题预览"])
        AC.Print(L["  |cFFFFD100/ft minimap [on|off|reset]|r — 小地图快捷按钮开关 / 重置位置"])
        AC.Print(L["  |cFFFFD100/ft screenshot [on|off|status]|r — 开关关键时刻自动截图（升级/副本/野外PvP/复仇）"])
        AC.Print(L["  |cFFFFD100/ft changelog|r — 查看插件内历代版本更新日志"])
        AC.Print(L["  |cFFFFD100/ft audit|r — 生成客户端接口与数据一致性只读审计报告"])
        AC.Print(L["  |cFFFFD100/ft lang [auto|zh|en]|r — 切换界面语言（自动 / 中文 / English）"])
        AC.Print(L["  |cFFFFD100/ft config|r / |cFFFFD100/ft stats|r / |cFFFFD100/ft prune|r — 设置 / 快捷统计 / 日志瘦身"])
    else
        AC.Print(L["未知命令，输入 |cFFFFD100/ft help|r 查看全部用法。"])
    end
end
