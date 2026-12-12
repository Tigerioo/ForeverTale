-- ForeverTale: Hunter Pet Chronicle, Stables/Training Dual-Engine Sync & Wild Beast Tooltip Engine
-- 100% zero CLEU, zero taint, zero idle OnUpdate, dual Classic (1.15.8) + Modern (1.60.1) API fallback.

local AC = _G.ForeverTale
if not AC then return end
local L = AC.L

local HP = {}
AC.HunterPets = HP

local function Data()
    return AC.HunterPetsData
end

local function IsPlayerHunter()
    if type(UnitClass) == "function" then
        local _, token = AC.SafeCall(UnitClass, "player")
        if AC.IsSafeValue(token) and type(token) == "string" then
            return token == "HUNTER"
        end
    end
    return (AC.db and AC.db.meta and AC.db.meta.classToken == "HUNTER") == true
end

function HP.IsCharacterHunter(charKey)
    local db, isLive
    if AC.Analytics and AC.Analytics.GetCharacterDB then
        db, isLive = AC.Analytics.GetCharacterDB(charKey)
    else
        db, isLive = AC.db, (not charKey or charKey == AC.charKey)
    end
    if isLive and IsPlayerHunter() then return true end
    return (db and db.meta and db.meta.classToken == "HUNTER") == true
end

local function EnsureStore(db)
    if not db then return nil end
    if type(db.hunterPets) ~= "table" then
        db.hunterPets = {}
    end
    local s = db.hunterPets
    if type(s.roster) ~= "table" then s.roster = {} end
    if type(s.learnedSkills) ~= "table" then s.learnedSkills = {} end
    if type(s.tamedNotable) ~= "table" then s.tamedNotable = {} end
    if type(s.wishlist) ~= "table" then s.wishlist = {} end
    return s
end

local function EnsureDiscoveries()
    if not ForeverTaleDB then return nil end
    if type(ForeverTaleDB.hunterPetDiscoveries) ~= "table" then
        ForeverTaleDB.hunterPetDiscoveries = {}
    end
    return ForeverTaleDB.hunterPetDiscoveries
end

local function ParseNpcIdFromGUID(guid)
    if not AC.IsSafeValue(guid) or type(guid) ~= "string" then return 0 end
    -- Classic / Modern GUID format: Creature-0-realm-instance-zone-npcId-spawnUid
    if type(strsplit) == "function" then
        local kind, _, _, _, _, npcIdStr = strsplit("-", guid)
        if (kind == "Creature" or kind == "Pet" or kind == "Vehicle") and npcIdStr then
            return tonumber(npcIdStr) or 0
        end
    end
    local m = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        or guid:match("^Pet%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        or guid:match("^Vehicle%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    return tonumber(m) or 0
end

local function ParsePetUidFromGUID(guid)
    if not AC.IsSafeValue(guid) or type(guid) ~= "string" then return nil end
    if not guid:match("^Pet%-") then return nil end
    local uid = guid:match("([^%-]+)$")
    if uid and uid ~= "" and uid ~= "0000000000000000" then
        return uid
    end
    return nil
end

local function MakePetKey(name, familyKey)
    local n = tostring(name or ""):match("^%s*(.-)%s*$")
    if n == "" then n = "Pet" end
    return n .. ":" .. tostring(familyKey or "cat")
end

local function GetPlayerCoordSafe()
    local mapId, zoneName = 0, ""
    if AC.GetPlayerMapInfo then
        mapId, zoneName = AC.GetPlayerMapInfo()
    end
    local px, py = 50, 50
    if mapId and mapId > 0 and C_Map and type(C_Map.GetPlayerMapPosition) == "function" then
        local pos = AC.SafeCall(C_Map.GetPlayerMapPosition, mapId, "player")
        if type(pos) == "table" and type(pos.GetXY) == "function" then
            local ok, x, y = pcall(pos.GetXY, pos)
            if ok and type(x) == "number" and type(y) == "number" and (x > 0 or y > 0) then
                px = math.floor(x * 1000 + 0.5) / 10
                py = math.floor(y * 1000 + 0.5) / 10
            end
        end
    end
    return mapId or 0, zoneName or "", px, py
end

local function IsWildBeastUnit(unit)
    if not unit or type(UnitExists) ~= "function" then return false end
    if AC.SafeBool(AC.SafeCall(UnitExists, unit)) ~= true then return false end
    if type(UnitIsPlayer) == "function" and AC.SafeBool(AC.SafeCall(UnitIsPlayer, unit)) == true then return false end
    if type(UnitPlayerControlled) == "function" and AC.SafeBool(AC.SafeCall(UnitPlayerControlled, unit)) == true then return false end
    if type(UnitIsDead) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDead, unit)) == true then return false end
    if type(UnitIsFriend) == "function" and AC.SafeBool(AC.SafeCall(UnitIsFriend, "player", unit)) == true then return false end
    if type(UnitCreatureType) == "function" then
        local ctype = AC.SafeString(AC.SafeCall(UnitCreatureType, unit), "")
        if ctype ~= "野兽" and ctype ~= "Beast" and ctype ~= "野獸" then
            return false
        end
    end
    return true
end

-- Track most recently targeted wild beast so taming attributes exact NPC ID, zone & notable match!
local lastTargetedBeast = nil
local lastActivePetKey = nil
local lastActivePetWasDead = false

local function RecordDiscoveryIfNovel(npcId, name, familyRaw, level, classification)
    local d = Data()
    if not d or not npcId or npcId <= 0 or not name or name == "" then return end
    if type(familyRaw) ~= "string" or familyRaw == "" then return end -- Skip untameable beasts (no creature family)
    if d.NOTABLE_BY_ID[npcId] then return end
    local mapId, zoneName, px, py = GetPlayerCoordSafe()
    local isCustomZone = d.FOREVER_CUSTOM_ZONES[zoneName] == true
    local isRare = (classification == "rare" or classification == "rareelite")
    if not isCustomZone and not isRare then return end
    local disc = EnsureDiscoveries()
    if not disc then return end
    -- Guard SavedVariables growth: cap at 200 account-wide organic discoveries
    if not disc[npcId] then
        local n = 0
        for _ in pairs(disc) do n = n + 1 end
        if n >= 200 then return end
    end
    local famKey = d.ResolveFamilyKey(familyRaw)
    local prev = disc[npcId]
    disc[npcId] = {
        npcId = npcId,
        name = name,
        family = famKey,
        familyRaw = familyRaw,
        level = level or 1,
        rarity = isRare and "rare" or "forever",
        mapId = mapId,
        zone = zoneName,
        x = px,
        y = py,
        discoveredAt = (prev and prev.discoveredAt) or AC.Now(),
        lastSeenAt = AC.Now(),
    }
end

function HP.OnTargetChanged()
    if not IsPlayerHunter() then return end
    if not IsWildBeastUnit("target") then return end
    local guid = AC.SafeCall(UnitGUID, "target")
    local npcId = ParseNpcIdFromGUID(guid)
    local name = AC.SafeString(AC.SafeCall(UnitName, "target"), "")
    local famRaw = type(UnitCreatureFamily) == "function" and AC.SafeString(AC.SafeCall(UnitCreatureFamily, "target"), "") or ""
    local lv = type(UnitLevel) == "function" and AC.SafeNumber(AC.SafeCall(UnitLevel, "target"), 0) or 0
    local cls = type(UnitClassification) == "function" and AC.SafeString(AC.SafeCall(UnitClassification, "target"), "") or ""
    if name == "" then return end
    local mapId, zoneName, px, py = GetPlayerCoordSafe()
    lastTargetedBeast = {
        npcId = npcId,
        name = name,
        familyRaw = famRaw,
        familyKey = Data() and Data().ResolveFamilyKey(famRaw) or "cat",
        level = lv,
        classification = cls,
        mapId = mapId,
        zone = zoneName,
        x = px,
        y = py,
        ts = AC.Now(),
    }
    RecordDiscoveryIfNovel(npcId, name, famRaw, lv, cls)
end

local function FormatPetDiet()
    if type(GetPetFoodTypes) ~= "function" then return "" end
    local ok, f1, f2, f3, f4, f5, f6 = pcall(GetPetFoodTypes)
    if not ok then return "" end
    local arr = {}
    for _, v in ipairs({ f1, f2, f3, f4, f5, f6 }) do
        if AC.IsSafeValue(v) and type(v) == "string" and v ~= "" then
            table.insert(arr, v)
        end
    end
    return table.concat(arr, "、")
end

-- ============================================================================
-- Active Pet Capture, Companionship Tick & Kill/Boss Credit (Zero CLEU!)
-- ============================================================================

function HP.ScanActivePet(isNewTameCandidate)
    if not AC.db or not IsPlayerHunter() then return nil end
    local s = EnsureStore(AC.db)
    if not s then return nil end

    local exists = type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, "pet")) == true
    if not exists then
        lastActivePetKey = nil
        return nil
    end

    local name = AC.SafeString(AC.SafeCall(UnitName, "pet"), "")
    if name == "" or name == "未知目标" or name == "Unknown" then return nil end

    local famRaw = type(UnitCreatureFamily) == "function" and AC.SafeString(AC.SafeCall(UnitCreatureFamily, "pet"), "") or ""
    local famKey = Data() and Data().ResolveFamilyKey(famRaw) or "cat"
    local famDef = Data() and Data().GetFamily(famKey) or nil
    local lv = type(UnitLevel) == "function" and AC.SafeNumber(AC.SafeCall(UnitLevel, "pet"), 1) or 1
    local icon = (type(GetPetIcon) == "function" and AC.SafeString(AC.SafeCall(GetPetIcon), "")) or (famDef and famDef.icon) or "Interface\\Icons\\Ability_Hunter_BeastTaming"
    local happiness = type(GetPetHappiness) == "function" and AC.SafeNumber(AC.SafeCall(GetPetHappiness), 0) or 0
    local loyalty = type(GetPetLoyalty) == "function" and AC.SafeString(AC.SafeCall(GetPetLoyalty), "") or ""
    local speed = 0
    if type(UnitAttackSpeed) == "function" then
        speed = AC.SafeNumber(AC.SafeCall(UnitAttackSpeed, "pet"), 0)
        if speed > 0 then speed = math.floor(speed * 100 + 0.5) / 100 end
    end
    local diet = FormatPetDiet()
    local guid = AC.SafeCall(UnitGUID, "pet")
    local npcId = ParseNpcIdFromGUID(guid)
    local petUid = ParsePetUidFromGUID(guid)
    local now = AC.Now()
    local _, zoneName = GetPlayerCoordSafe()

    local key = MakePetKey(name, famKey)
    -- Detect pet rename via persistent Pet GUID instance UID so companionship & memo carry over!
    if not s.roster[key] and petUid then
        for oldKey, oldRec in pairs(s.roster) do
            if oldRec.petUid == petUid and oldRec.familyKey == famKey then
                oldRec.key = key
                oldRec.name = name
                s.roster[key] = oldRec
                s.roster[oldKey] = nil
                break
            end
        end
    end

    -- Clear "active" status on other pets before marking this one active
    for k, rec in pairs(s.roster) do
        if k ~= key and rec.status == "active" then
            rec.status = "stabled"
        end
    end

    local isNew = (s.roster[key] == nil)
    local rec = s.roster[key]
    if not rec then
        rec = {
            key = key,
            name = name,
            family = famRaw ~= "" and famRaw or (famDef and famDef.nameZh or ""),
            familyKey = famKey,
            icon = icon,
            level = lv,
            minLevel = lv,
            maxLevel = lv,
            firstSeenAt = now,
            lastSeenAt = now,
            activeSec = 0,
            killsTogether = 0,
            bossKillsTogether = 0,
            deaths = 0,
            status = "active",
            note = "",
        }
        s.roster[key] = rec
    end

    rec.name = name
    rec.familyKey = famKey
    if famRaw ~= "" then rec.family = famRaw end
    if icon ~= "" then rec.icon = icon end
    rec.level = lv
    rec.minLevel = math.min(rec.minLevel or lv, lv)
    rec.maxLevel = math.max(rec.maxLevel or lv, lv)
    rec.lastSeenAt = now
    rec.status = "active"
    if happiness > 0 then rec.happiness = happiness end
    if loyalty ~= "" then rec.loyalty = loyalty end
    if diet ~= "" then rec.diet = diet end
    if speed > 0 then rec.attackSpeed = speed end
    if petUid then rec.petUid = petUid end
    if npcId > 0 and (not rec.npcId or rec.npcId == 0) then rec.npcId = npcId end

    -- Auto-light Rare Codex for any summoned pet whose GUID NPC ID matches a Notable Pet (even if renamed!)
    if rec.npcId and rec.npcId > 0 then
        local byNpc = Data() and Data().NOTABLE_BY_ID[rec.npcId]
        if byNpc then
            rec.displayId = rec.displayId or byNpc.displayId
            if not s.tamedNotable[byNpc.npcId] then
                s.tamedNotable[byNpc.npcId] = {
                    at = rec.tamedAt or now,
                    zone = rec.tamedZone or zoneName,
                    level = rec.level or lv,
                    petName = name,
                }
            end
        end
    end

    -- Attribute newly tamed wild beast (NPC ID + notable pet check-off + tame coordinates!)
    if (isNew or isNewTameCandidate) and lastTargetedBeast and (now - (lastTargetedBeast.ts or 0)) <= 35 then
        local tb = lastTargetedBeast
        if tb.familyKey == famKey or tb.name == name then
            if tb.npcId and tb.npcId > 0 then
                rec.npcId = tb.npcId
                local notable = Data() and Data().NOTABLE_BY_ID[tb.npcId]
                if notable then
                    rec.displayId = notable.displayId
                    s.tamedNotable[tb.npcId] = s.tamedNotable[tb.npcId] or {
                        at = now,
                        zone = tb.zone or zoneName,
                        level = lv,
                        petName = name,
                    }
                    if AC.Audio and AC.Audio.Play then AC.Audio.Play("glory_seal") end
                end
            end
            if not rec.tamedAt then
                rec.tamedAt = now
                rec.tamedZone = tb.zone ~= "" and tb.zone or zoneName
                rec.tamedLevel = lv
            end
            RecordDiscoveryIfNovel(tb.npcId, tb.name, tb.familyRaw, tb.level, tb.classification)
        end
    elseif isNew and not rec.tamedAt then
        rec.tamedAt = now
        rec.tamedZone = zoneName
        rec.tamedLevel = lv
    end

    -- Also match notable pet by exact original name (e.g., player kept "断牙" / "Broken Tooth")
    local byName = Data() and Data().NOTABLE_BY_NAME[name]
    if byName then
        rec.npcId = rec.npcId or byName.npcId
        rec.displayId = rec.displayId or byName.displayId
        if not s.tamedNotable[byName.npcId] then
            s.tamedNotable[byName.npcId] = {
                at = rec.tamedAt or now,
                zone = rec.tamedZone or zoneName,
                level = rec.level or lv,
                petName = name,
            }
        end
    end

    -- Track death transition cleanly without noisy UNIT_HEALTH hooks
    local isDead = type(UnitIsDead) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDead, "pet")) == true
    if isDead and not lastActivePetWasDead and lastActivePetKey == key then
        rec.deaths = (rec.deaths or 0) + 1
    end
    lastActivePetWasDead = isDead
    lastActivePetKey = key

    -- Opportunistically detect skills currently known by the active pet from Pet Spellbook
    HP.ScanPetSpellbook()
    return rec
end

function HP.OnZoneTick(deltaSec)
    if not AC.db or not IsPlayerHunter() then return end
    local dt = tonumber(deltaSec) or 0
    if dt <= 0 then return end
    local rec = HP.ScanActivePet(false)
    if rec and not lastActivePetWasDead then
        rec.activeSec = (rec.activeSec or 0) + dt
    end
end

function HP.OnKillCredit(isBoss)
    if not AC.db or not IsPlayerHunter() then return end
    local exists = type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, "pet")) == true
    if not exists then return end
    local isDead = type(UnitIsDead) == "function" and AC.SafeBool(AC.SafeCall(UnitIsDead, "pet")) == true
    if isDead then return end
    local rec = HP.ScanActivePet(false)
    if not rec then return end
    if isBoss then
        rec.bossKillsTogether = (rec.bossKillsTogether or 0) + 1
    else
        rec.killsTogether = (rec.killsTogether or 0) + 1
    end
end

-- ============================================================================
-- Dual-Engine Stables Scanner (Classic GetStablePetInfo + Modern C_StableInfo)
-- ============================================================================

function HP.ScanStables()
    if not AC.db or not IsPlayerHunter() then return 0 end
    local s = EnsureStore(AC.db)
    if not s then return 0 end

    local seenKeys = {}
    local count = 0
    local now = AC.Now()

    local function UpsertStabled(name, famRaw, lv, icon, displayId, isActiveSlot)
        if type(name) ~= "string" or name == "" then return end
        local famKey = Data() and Data().ResolveFamilyKey(famRaw) or "cat"
        local famDef = Data() and Data().GetFamily(famKey) or nil
        local key = MakePetKey(name, famKey)
        seenKeys[key] = true
        count = count + 1

        local rec = s.roster[key]
        if not rec then
            rec = {
                key = key,
                name = name,
                family = (type(famRaw) == "string" and famRaw ~= "") and famRaw or (famDef and famDef.nameZh or ""),
                familyKey = famKey,
                icon = (type(icon) == "string" and icon ~= "") and icon or (famDef and famDef.icon) or "Interface\\Icons\\Ability_Hunter_BeastTaming",
                level = lv or 1,
                minLevel = lv or 1,
                maxLevel = lv or 1,
                firstSeenAt = now,
                lastSeenAt = now,
                activeSec = 0,
                killsTogether = 0,
                bossKillsTogether = 0,
                deaths = 0,
                note = "",
            }
            s.roster[key] = rec
        end
        rec.level = lv or rec.level or 1
        rec.minLevel = math.min(rec.minLevel or rec.level, rec.level)
        rec.maxLevel = math.max(rec.maxLevel or rec.level, rec.level)
        rec.lastSeenAt = now
        rec.status = isActiveSlot and "active" or "stabled"
        if displayId and displayId > 0 then rec.displayId = displayId end
        if type(icon) == "string" and icon ~= "" then rec.icon = icon end
        if type(famRaw) == "string" and famRaw ~= "" then rec.family = famRaw end
    end

    -- Path A: Modern C_StableInfo (12.x / Forever 1.60.1 engine if present)
    if C_StableInfo and type(C_StableInfo.GetAllPets) == "function" then
        local all = AC.SafeCall(C_StableInfo.GetAllPets)
        if type(all) == "table" and #all > 0 then
            for _, p in ipairs(all) do
                if type(p) == "table" then
                    local pName = AC.SafeString(p.name, "")
                    if pName ~= "" then
                        UpsertStabled(
                            pName,
                            AC.SafeString(p.familyName or p.type, ""),
                            AC.SafeNumber(p.level, 1),
                            AC.SafeString(p.icon, ""),
                            AC.SafeNumber(p.displayID, 0),
                            AC.SafeBool(p.isActive) == true
                        )
                    end
                end
            end
        end
    elseif C_StableInfo and type(C_StableInfo.GetStabledPetInfo) == "function" then
        local maxSlots = (type(C_StableInfo.GetNumStablePets) == "function" and AC.SafeNumber(AC.SafeCall(C_StableInfo.GetNumStablePets), 10)) or 10
        for slot = 1, math.max(5, maxSlots) do
            local p = AC.SafeCall(C_StableInfo.GetStabledPetInfo, slot)
            if type(p) == "table" then
                local pName = AC.SafeString(p.name, "")
                if pName ~= "" then
                    UpsertStabled(
                        pName,
                        AC.SafeString(p.familyName or p.type, ""),
                        AC.SafeNumber(p.level, 1),
                        AC.SafeString(p.icon, ""),
                        AC.SafeNumber(p.displayID, 0),
                        false
                    )
                end
            end
        end
    end

    -- Path B: Classic GetStablePetInfo(0..5) fallback (0 = active slot, 1..N = stable slots)
    if count == 0 and type(GetStablePetInfo) == "function" then
        local maxSlots = tonumber(NUM_PET_STABLE_SLOTS) or 4
        for slot = 0, math.max(4, maxSlots) do
            local ok, icon, name, lv, fam = pcall(GetStablePetInfo, slot)
            if ok and AC.IsSafeValue(name) and type(name) == "string" and name ~= "" then
                UpsertStabled(name, AC.SafeString(fam, ""), AC.SafeNumber(lv, 1), AC.SafeString(icon, ""), 0, slot == 0)
            end
        end
    end

    -- Always include live active pet in seenKeys
    local activeRec = HP.ScanActivePet(false)
    if activeRec then seenKeys[activeRec.key] = true end

    -- Any pet that was active/stabled before but is gone during a real Stable scan moves to Retired Memorial!
    if count > 0 then
        for key, rec in pairs(s.roster) do
            if not seenKeys[key] and (rec.status == "active" or rec.status == "stabled") then
                rec.status = "retired"
                rec.retiredAt = rec.retiredAt or now
            end
        end
        s.lastStableSyncAt = now
    end

    return count
end

-- ============================================================================
-- Dual-Engine Beast Training Skill Scanner (CRAFT_SHOW + Pet Spellbook)
-- ============================================================================

local function ParseRankNumber(rankStr)
    if not AC.IsSafeValue(rankStr) or type(rankStr) ~= "string" then return 0 end
    local n = rankStr:match("(%d+)")
    return tonumber(n) or 0
end

local function MarkSkillLearned(s, rawName, rawSub)
    local d = Data()
    if not s or not d or type(rawName) ~= "string" or rawName == "" then return false end
    local skKey = d.SKILL_BY_NAME[rawName] or d.SKILL_BY_NAME[rawName:lower()]
    if not skKey then
        -- Handle combined strings like "撕咬 (等级 7)" or "Bite (Rank 7)"
        local base = rawName:match("^(.-)%s*[%(（]")
        if base then
            base = base:match("^%s*(.-)%s*$")
            skKey = d.SKILL_BY_NAME[base] or d.SKILL_BY_NAME[base:lower()]
        end
    end
    if not skKey then return false end
    local rank = ParseRankNumber(rawSub)
    if rank <= 0 then rank = ParseRankNumber(rawName) end
    if rank <= 0 then rank = 1 end
    local id = skKey .. ":" .. tostring(rank)
    if not s.learnedSkills[id] then
        s.learnedSkills[id] = true
        return true
    end
    return false
end

function HP.ScanBeastTraining()
    if not AC.db or not IsPlayerHunter() then return 0 end
    local s = EnsureStore(AC.db)
    if not s then return 0 end
    local added = 0

    if type(GetNumCrafts) == "function" and type(GetCraftInfo) == "function" then
        local num = AC.SafeNumber(AC.SafeCall(GetNumCrafts), 0)
        for i = 1, num do
            local ok, craftName, craftSub = pcall(GetCraftInfo, i)
            if ok and AC.IsSafeValue(craftName) and type(craftName) == "string" then
                if MarkSkillLearned(s, craftName, AC.SafeString(craftSub, "")) then
                    added = added + 1
                end
            end
        end
    end

    if added > 0 then
        s.lastTrainingSyncAt = AC.Now()
    end
    return added
end

function HP.ScanPetSpellbook()
    if not AC.db or not IsPlayerHunter() then return 0 end
    local s = EnsureStore(AC.db)
    if not s then return 0 end
    local added = 0
    local bookType = BOOKTYPE_PET or "pet"

    if type(HasPetSpells) == "function" then
        local okN, numSpells = pcall(HasPetSpells)
        local n = (okN and AC.SafeNumber(numSpells, 0)) or 0
        for i = 1, n do
            if type(GetSpellBookItemName) == "function" then
                local ok, spName, spSub = pcall(GetSpellBookItemName, i, bookType)
                if ok and AC.IsSafeValue(spName) and type(spName) == "string" then
                    if MarkSkillLearned(s, spName, AC.SafeString(spSub, "")) then
                        added = added + 1
                    end
                end
            elseif C_SpellBook and type(C_SpellBook.GetSpellBookItemName) == "function" then
                local petBank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet) or 1
                local ok, spName, spSub = pcall(C_SpellBook.GetSpellBookItemName, i, petBank)
                if ok and AC.IsSafeValue(spName) and type(spName) == "string" then
                    if MarkSkillLearned(s, spName, AC.SafeString(spSub, "")) then
                        added = added + 1
                    end
                end
            end
        end
    end
    return added
end

-- ============================================================================
-- User Manual Mutations (Wishlist, Tamed Mark, Skill Mark, Pet Memo)
-- ============================================================================

function HP.ToggleWishlist(charKey, npcId)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local s = EnsureStore(db)
    if not s or not npcId then return false end
    if s.wishlist[npcId] then
        s.wishlist[npcId] = nil
        return false
    else
        s.wishlist[npcId] = true
        return true
    end
end

function HP.ToggleTamedNotable(charKey, npcId)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local s = EnsureStore(db)
    if not s or not npcId then return false end
    if s.tamedNotable[npcId] then
        s.tamedNotable[npcId] = nil
        return false
    else
        local pet = Data() and Data().NOTABLE_BY_ID[npcId]
        s.tamedNotable[npcId] = {
            at = AC.Now(),
            zone = pet and pet.zoneZh or "",
            level = pet and pet.level or 1,
            petName = pet and pet.nameZh or "",
            manual = true,
        }
        return true
    end
end

function HP.ToggleLearnedSkill(charKey, skillKey, rank)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local s = EnsureStore(db)
    if not s or not skillKey or not rank then return false end
    local id = tostring(skillKey) .. ":" .. tostring(rank)
    if s.learnedSkills[id] then
        s.learnedSkills[id] = nil
        return false
    else
        s.learnedSkills[id] = true
        return true
    end
end

function HP.SetPetNote(charKey, petKey, noteText)
    local db = select(1, AC.Analytics.GetCharacterDB(charKey))
    local s = EnsureStore(db)
    if not s or not petKey or not s.roster[petKey] then return false end
    s.roster[petKey].note = tostring(noteText or ""):sub(1, 140)
    return true
end

-- ============================================================================
-- Read / Query View Models (for HunterPetsView + Sidebar Badge)
-- ============================================================================

function HP.GetSummary(charKey)
    local db, isLive = AC.Analytics.GetCharacterDB(charKey)
    if isLive and IsPlayerHunter() then
        HP.ScanActivePet(false)
    end
    local s = EnsureStore(db) or { roster = {}, learnedSkills = {}, tamedNotable = {}, wishlist = {} }
    local d = Data()

    local rosterList = {}
    local activePet = nil
    local activeAndStabled, retiredCount = 0, 0
    for _, rec in pairs(s.roster) do
        table.insert(rosterList, rec)
        if rec.status == "active" then
            activePet = rec
            activeAndStabled = activeAndStabled + 1
        elseif rec.status == "stabled" then
            activeAndStabled = activeAndStabled + 1
        else
            retiredCount = retiredCount + 1
        end
    end
    table.sort(rosterList, function(a, b)
        local pa = (a.status == "active" and 1) or (a.status == "stabled" and 2) or 3
        local pb = (b.status == "active" and 1) or (b.status == "stabled" and 2) or 3
        if pa ~= pb then return pa < pb end
        if (a.activeSec or 0) ~= (b.activeSec or 0) then return (a.activeSec or 0) > (b.activeSec or 0) end
        return (a.lastSeenAt or 0) > (b.lastSeenAt or 0)
    end)

    local learnedCount = 0
    for _, v in pairs(s.learnedSkills) do
        if v then learnedCount = learnedCount + 1 end
    end
    local totalSkillRanks = d and d.GetTotalSkillRanks() or 57

    local tamedNotableCount = 0
    for _, v in pairs(s.tamedNotable) do
        if v then tamedNotableCount = tamedNotableCount + 1 end
    end
    local totalNotable = d and #(d.NOTABLE_PETS or {}) or 49

    -- Merge WoW Forever account-wide wild discoveries into codex list!
    local discoveries = {}
    if ForeverTaleDB and type(ForeverTaleDB.hunterPetDiscoveries) == "table" then
        for _, disc in pairs(ForeverTaleDB.hunterPetDiscoveries) do
            table.insert(discoveries, disc)
        end
        table.sort(discoveries, function(a, b) return (a.discoveredAt or 0) > (b.discoveredAt or 0) end)
    end

    local charLv = (db and db.summary and db.summary.currentLevel) or 1
    if isLive and type(UnitLevel) == "function" then
        charLv = AC.SafeNumber(AC.SafeCall(UnitLevel, "player"), charLv)
    end

    return {
        charLevel = charLv,
        activePet = activePet,
        roster = rosterList,
        activeAndStabled = activeAndStabled,
        retiredCount = retiredCount,
        learnedSkills = s.learnedSkills,
        learnedCount = learnedCount,
        totalSkillRanks = totalSkillRanks,
        tamedNotable = s.tamedNotable,
        tamedNotableCount = tamedNotableCount,
        totalNotable = totalNotable,
        wishlist = s.wishlist,
        discoveries = discoveries,
    }
end

-- ============================================================================
-- Wild Beast Tooltip Enhancement (Zero-Taint TooltipDataProcessor + Classic Fallback)
-- ============================================================================

local function ResolveUnitFromTooltip(tooltip, data)
    if tooltip and type(tooltip.GetUnit) == "function" then
        local ok, _, unit = pcall(tooltip.GetUnit, tooltip)
        if ok and AC.IsSafeValue(unit) and type(unit) == "string" and unit ~= "" then
            return unit
        end
    end
    if type(data) == "table" and AC.IsSafeValue(data.guid) then
        if type(UnitExists) == "function" and AC.SafeBool(AC.SafeCall(UnitExists, "mouseover")) == true then
            return "mouseover"
        end
    end
    return nil
end

function HP.AppendBeastTooltip(tooltip, unit, data)
    if not tooltip or not AC.db then return false end
    if AC.GetSetting("beastTooltipHint") == false then return false end
    if not IsPlayerHunter() then return false end

    unit = unit or ResolveUnitFromTooltip(tooltip, data)
    if not unit or not IsWildBeastUnit(unit) then return false end

    local guid = AC.SafeCall(UnitGUID, unit)
    local npcId = ParseNpcIdFromGUID(guid)
    if npcId <= 0 and type(data) == "table" and AC.IsSafeValue(data.guid) then
        npcId = ParseNpcIdFromGUID(data.guid)
    end
    local name = AC.SafeString(AC.SafeCall(UnitName, unit), "")
    local famRaw = type(UnitCreatureFamily) == "function" and AC.SafeString(AC.SafeCall(UnitCreatureFamily, unit), "") or ""
    local lv = type(UnitLevel) == "function" and AC.SafeNumber(AC.SafeCall(UnitLevel, unit), 0) or 0
    local cls = type(UnitClassification) == "function" and AC.SafeString(AC.SafeCall(UnitClassification, unit), "") or ""

    if name == "" and npcId <= 0 then return false end

    -- Record WoW Forever custom-zone / rare discoveries passively on hover!
    RecordDiscoveryIfNovel(npcId, name, famRaw, lv, cls)

    -- Dedup per tooltip refresh
    local stamp = tostring(npcId) .. ":" .. name
    local curLines = (type(tooltip.NumLines) == "function" and AC.SafeNumber(AC.SafeCall(tooltip.NumLines, tooltip), 0)) or 0
    if tooltip._ftBeastStamp == stamp and (tooltip._ftBeastLines or 0) == curLines and curLines > 0 then
        return false
    end

    local d = Data()
    if not d then return false end
    local s = EnsureStore(AC.db)
    local isEn = AC.IsEnglish and AC.IsEnglish()

    local notable = (npcId > 0 and d.NOTABLE_BY_ID[npcId]) or d.NOTABLE_BY_NAME[name]
    local skillHits = (npcId > 0 and d.SKILL_MOBS_BY_NPCID[npcId]) or d.SKILL_MOBS_BY_NAME[name]

    if not notable and (not skillHits or #skillHits == 0) then
        return false
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("|cFFC89B3C★ ForeverTale|r |cFF9E9484· " .. L["猎宠图谱"] .. "|r")

    if notable then
        local tamed = s and s.tamedNotable[notable.npcId] ~= nil
        local tag = tamed and L["|cFF4ADE80★ 已收集|r"] or L["|cFFF0CB7E○ 图鉴明星宠|r"]
        local speedStr = string.format(L["攻速 %.1f"], notable.speed or 2.0)
        tooltip:AddDoubleLine(tag, speedStr, 0.96, 0.84, 0.46, 0.56, 0.90, 0.86)
        local note = isEn and notable.noteEn or notable.noteZh
        if note and note ~= "" then
            tooltip:AddLine(note, 0.86, 0.82, 0.72, true)
        end
    end

    if skillHits and #skillHits > 0 then
        local seenSk = {}
        for _, sk in ipairs(skillHits) do
            local id = sk.skillKey .. ":" .. tostring(sk.rank)
            if not seenSk[id] then
                seenSk[id] = true
                local skName = isEn and sk.nameEn or sk.nameZh
                local learned = s and s.learnedSkills[id] == true
                if learned then
                    tooltip:AddDoubleLine(
                        L["已掌握技能："],
                        string.format(L["%s（等级 %d）"], skName, sk.rank),
                        0.60, 0.58, 0.52, 0.64, 0.62, 0.56
                    )
                else
                    tooltip:AddDoubleLine(
                        L["★ 可学习未拥有技能："],
                        string.format(L["%s（等级 %d）"], skName, sk.rank),
                        0.46, 0.94, 0.62, 0.99, 0.88, 0.46
                    )
                end
            end
        end
    end

    tooltip._ftBeastStamp = stamp
    tooltip._ftBeastLines = (type(tooltip.NumLines) == "function" and AC.SafeNumber(AC.SafeCall(tooltip.NumLines, tooltip), 0)) or (curLines + 3)
    return true
end

local beastTooltipHooked = false
local function ResetBeastTooltipStamp(tt)
    if tt then
        tt._ftBeastStamp = nil
        tt._ftBeastLines = nil
    end
end

function HP.InstallBeastTooltipHook()
    if beastTooltipHooked then return end
    beastTooltipHooked = true

    if GameTooltip and type(GameTooltip.HookScript) == "function" then
        if type(GameTooltip.HasScript) ~= "function" or GameTooltip:HasScript("OnTooltipCleared") then
            pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", ResetBeastTooltipStamp)
        end
        if type(GameTooltip.HasScript) ~= "function" or GameTooltip:HasScript("OnHide") then
            pcall(GameTooltip.HookScript, GameTooltip, "OnHide", ResetBeastTooltipStamp)
        end
    end

    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == "function" and unitType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, unitType, function(tooltip, data)
            if tooltip == GameTooltip then
                HP.AppendBeastTooltip(tooltip, nil, data)
            end
        end)
    elseif GameTooltip and type(GameTooltip.HookScript) == "function" then
        if type(GameTooltip.HasScript) ~= "function" or GameTooltip:HasScript("OnTooltipSetUnit") then
            pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tt)
                HP.AppendBeastTooltip(tt)
            end)
        end
    end
end

-- ============================================================================
-- Live Event Subscriptions (Zero CLEU, Minimal Overhead)
-- ============================================================================

local initialized = false
function HP.Init()
    if initialized then return end
    initialized = true
    HP.InstallBeastTooltipHook()
    if IsPlayerHunter() then
        if C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0.5, function()
                HP.ScanActivePet(false)
            end)
        else
            HP.ScanActivePet(false)
        end
    end
end

if AC.db then
    HP.Init()
else
    AC.RegisterEvent("PLAYER_LOGIN", function()
        HP.Init()
    end)
end

AC.RegisterEvent("UNIT_PET", function(unit)
    if unit == "player" and IsPlayerHunter() then
        C_Timer.After(0.25, function()
            HP.ScanActivePet(true)
        end)
    end
end)

AC.RegisterEvent("PET_UI_UPDATE", function()
    if IsPlayerHunter() then HP.ScanActivePet(false) end
end)

AC.RegisterEvent("PET_STABLE_SHOW", function()
    if IsPlayerHunter() then
        C_Timer.After(0.15, function() HP.ScanStables() end)
    end
end)

AC.RegisterEvent("PET_STABLE_UPDATE", function()
    if IsPlayerHunter() then HP.ScanStables() end
end)

AC.RegisterEvent("CRAFT_SHOW", function()
    if IsPlayerHunter() then HP.ScanBeastTraining() end
end)

AC.RegisterEvent("CRAFT_UPDATE", function()
    if IsPlayerHunter() then HP.ScanBeastTraining() end
end)

AC.RegisterEvent("PLAYER_TARGET_CHANGED", function()
    if IsPlayerHunter() then HP.OnTargetChanged() end
end)
