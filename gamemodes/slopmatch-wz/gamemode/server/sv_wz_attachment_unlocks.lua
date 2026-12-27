-- ============================================================
-- Duplicate ARC9 weapon pickup -> unlock attachments (WZ/Slopmatch)
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.AttUnlock = SLOPMATCH_WZ.AttUnlock or {}
local U = SLOPMATCH_WZ.AttUnlock

local function dbg(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][AttUnlock] " .. tostring(msg))
    end
end

local function notify(ply, msg)
    if not IsValid(ply) then return end
    if not (SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_att_unlock_notify", true)) then return end
    ply:ChatPrint("[WZ] " .. msg)
end

local function getProgressEntry(ply, class)
    if not IsValid(ply) then return nil end
    local pd = GetPlayerData and GetPlayerData(ply) or nil
    if not pd then return nil end
    pd.weaponProgress = pd.weaponProgress or {}
    pd.weaponProgress[class] = pd.weaponProgress[class] or { xp = 0, level = 1 }
    local entry = pd.weaponProgress[class]
    entry.bonusUnlocks = entry.bonusUnlocks or {}
    return entry, pd
end

function U.GetBonusUnlocks(ply, class)
    local entry = getProgressEntry(ply, class)
    if not entry then return {} end
    return entry.bonusUnlocks or {}
end

function U.HasBonusUnlock(ply, class, attID)
    local bonus = U.GetBonusUnlocks(ply, class)
    return bonus[attID] == true
end

function U.AddBonusUnlock(ply, class, attID)
    local entry = getProgressEntry(ply, class)
    if not entry then return false end
    entry.bonusUnlocks = entry.bonusUnlocks or {}
    if entry.bonusUnlocks[attID] then return false end
    entry.bonusUnlocks[attID] = true
    return true
end

-- Wrap TDM unlock checks to include bonus unlocks (runtime, no base mod).
function U.InstallWrappers()
    if U._wrapped then return end
    U._wrapped = true

    if type(TDM_GetWeaponUnlockedAttachments) == "function" then
        U._oldGetUnlocked = U._oldGetUnlocked or TDM_GetWeaponUnlockedAttachments
        TDM_GetWeaponUnlockedAttachments = function(progress, class)
            local out = U._oldGetUnlocked(progress, class) or {}
            local entry = progress and progress[class]
            if entry and istable(entry.bonusUnlocks) then
                for attID, v in pairs(entry.bonusUnlocks) do
                    if v == true and attID and attID ~= "" then out[attID] = true end
                end
            end
            return out
        end
    end

    if type(TDM_IsAttachmentUnlocked) == "function" then
        U._oldIsUnlocked = U._oldIsUnlocked or TDM_IsAttachmentUnlocked
        TDM_IsAttachmentUnlocked = function(progress, class, attID)
            if not attID or attID == "" then return false end
            local entry = progress and progress[class]
            if entry and istable(entry.bonusUnlocks) and entry.bonusUnlocks[attID] == true then
                return true
            end
            return U._oldIsUnlocked(progress, class, attID)
        end
    end

    dbg("Installed TDM unlock wrappers")
end

local function catList(v)
    if type(v) == "table" then return v end
    if v then return {v} end
    return {}
end

local function attFitsSlot(entry, slotCats)
    if not entry or not slotCats then return false end
    local sl = catList(slotCats)
    local al = catList(entry.Category)
    for _, sc in ipairs(sl) do
        if type(sc) == "string" and sc ~= "" then
            local lsc = string.lower(sc)
            for _, ac in ipairs(al) do
                if type(ac) == "string" and string.lower(ac) == lsc then return true end
            end
        end
    end
    return false
end

local function isCosmetic(entry)
    if entry.IsSkin == true or entry.Skin == true then return true end
    local cats = catList(entry.Category)
    for _, c in ipairs(cats) do
        local lc = string.lower(tostring(c))
        if lc:find("camo",1,true) or lc:find("skin",1,true) or lc:find("paint",1,true)
            or lc:find("sticker",1,true) or lc:find("charm",1,true) or lc:find("decal",1,true)
            or lc:find("cosmetic",1,true) or lc:find("reticle",1,true) then
            return true
        end
    end
    return false
end

function U.GetCompatibleAttachments(weaponClass)
    local reg = ARC9 and (ARC9.AttachmentTable or ARC9.Attachments) or nil
    local swep = weapons.Get(weaponClass)
    if not reg or not swep or type(swep.Attachments) ~= "table" then return {} end

    local allowCosmetics = SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_att_unlock_cosmetics", false)
    local out = {}
    local seen = {}
    for slotIdx, slot in ipairs(swep.Attachments) do
        if type(slot) == "table" and slot.Category then
            for id, entry in pairs(reg) do
                if type(entry) == "table" and type(id) == "string" and not seen[id] then
                    if attFitsSlot(entry, slot.Category) then
                        if allowCosmetics or not isCosmetic(entry) then
                            seen[id] = true
                            out[#out+1] = { id = id, slot = slotIdx, name = entry.PrintName or entry.ShortName or id }
                        end
                    end
                end
            end
        end
    end
    return out
end

local function getWeaponDisplayName(class)
    local def = TDM_GetWeaponDef and TDM_GetWeaponDef(class)
    if def and def.name then return def.name end
    local swep = weapons.Get(class)
    if swep and swep.PrintName then return swep.PrintName end
    return class
end

local function getAttDisplayName(attID)
    local reg = ARC9 and (ARC9.AttachmentTable or ARC9.Attachments) or nil
    local entry = reg and reg[attID]
    if entry then return entry.PrintName or entry.ShortName or attID end
    return attID
end

function U.GetLockedCompatible(ply, class)
    local pd = GetPlayerData and GetPlayerData(ply)
    local progress = (pd and pd.weaponProgress) or {}
    local compatible = U.GetCompatibleAttachments(class)
    local locked = {}
    for _, a in ipairs(compatible) do
        local unlocked = false
        if TDM_IsAttachmentUnlocked then
            unlocked = TDM_IsAttachmentUnlocked(progress, class, a.id)
        end
        if not unlocked then locked[#locked+1] = a end
    end
    return locked, compatible
end

function U.GrantRandomUnlocks(ply, class)
    if not IsValid(ply) or not class or class == "" then return {} end
    if not (SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_att_unlock_enabled", true)) then return {} end

    local count = math.Clamp(SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_att_unlock_count", 1), 0, 10)
    local maxBatch = math.Clamp(SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_att_unlock_batch_max", 1), 1, 10)
    if count == 0 then
        count = math.random(1, maxBatch)
    end

    local locked = U.GetLockedCompatible(ply, class)
    if #locked == 0 then
        dbg("No locked compatible attachments left for " .. class)
        return {}, true -- all unlocked
    end

    -- shuffle
    for i = #locked, 2, -1 do local j = math.random(i); locked[i], locked[j] = locked[j], locked[i] end

    local granted = {}
    for i = 1, math.min(count, #locked) do
        local att = locked[i]
        if U.AddBonusUnlock(ply, class, att.id) then
            granted[#granted+1] = att.id
        end
    end

    if #granted > 0 then
        -- persist/sync via normal TDM paths where available
        local pd = GetPlayerData and GetPlayerData(ply)
        if pd then
            pd.weaponProgress = pd.weaponProgress or {}
        end
        if TDM_SavePlayerData then pcall(TDM_SavePlayerData, ply) end
        if TDM_SyncPlayerData then pcall(TDM_SyncPlayerData, ply) end
        if SERVER and net and util and util.NetworkStringToID("TDM_SyncWeaponProgress") ~= 0 then
            local ok, payload = pcall(util.TableToJSON, {
                weaponProgress = (pd and pd.weaponProgress) or {},
                weaponAttachments = (pd and pd.weaponAttachments) or {},
            })
            if ok and payload then
                net.Start("TDM_SyncWeaponProgress")
                net.WriteString(payload)
                net.Send(ply)
            end
        end
    end

    return granted, false
end

function U.OnDuplicatePickup(ply, wep, class)
    local granted, allUnlocked = U.GrantRandomUnlocks(ply, class)
    local wname = getWeaponDisplayName(class)

    if #granted > 0 then
        local names = {}
        for i, id in ipairs(granted) do
            names[#names+1] = getAttDisplayName(id)
            if i >= 3 then
                if #granted > 3 then names[#names+1] = "+" .. (#granted - 3) .. " more" end
                break
            end
        end
        notify(ply, "Unlocked " .. table.concat(names, ", ") .. " for " .. wname)
        dbg(ply:Nick() .. " unlocked " .. #granted .. " attachment(s) for " .. class)
    elseif allUnlocked then
        dbg("All attachments already unlocked for " .. class)
        -- silent by default
    end

    -- Optionally remove the ground duplicate to avoid clutter (loot weapons)
    if IsValid(wep) and wep.WZ_Loot then
        timer.Simple(0, function() if IsValid(wep) then wep:Remove() end end)
    end
end

hook.Add("PlayerCanPickupWeapon", "SlopmatchWZ_DuplicateWeaponUnlock", function(ply, wep)
    if not IsValid(ply) or not IsValid(wep) then return end
    if not (SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_att_unlock_enabled", true)) then return end

    local class = wep:GetClass()
    if not class or class == "" then return end

    -- only ARC9 weapons
    local isArc9 = wep.ARC9 == true
    if not isArc9 then
        local swep = weapons.Get(class)
        isArc9 = swep and swep.ARC9 == true
    end
    if not isArc9 then return end

    -- only when player already owns same class
    if not ply:HasWeapon(class) then return end

    -- Don't interfere with normal WZ loot locked attachment reapply (it also hooks this)
    U.OnDuplicatePickup(ply, wep, class)

    -- deny duplicate pickup (player already owns it)
    return false
end)

hook.Add("Initialize", "SlopmatchWZ_AttUnlockInit", function()
    timer.Simple(0, function() U.InstallWrappers() end)
end)
hook.Add("InitPostEntity", "SlopmatchWZ_AttUnlockInit2", function()
    timer.Simple(1, function() U.InstallWrappers() end)
end)
