SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Loot = SLOPMATCH_WZ.Loot or {}

local L = SLOPMATCH_WZ.Loot
L.Spawned = L.Spawned or {}

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Loot] " .. tostring(msg))
    end
end

function L.Cleanup()
    for _, ent in ipairs(L.Spawned) do
        if IsValid(ent) then ent:Remove() end
    end
    L.Spawned = {}

    -- RWC cleanup (if present)
    if istable(spawnedChests) then
        for _, ent in ipairs(spawnedChests) do
            if IsValid(ent) then ent:Remove() end
        end
        table.Empty(spawnedChests)
    end
    timer.Remove("RWC_SpawnTimer")
end

local function getWeaponPool()
    local pool = {}
    local weps = (TDM_CONFIG and TDM_CONFIG.Weapons) or {}
    for _, def in ipairs(weps) do
        if type(def) == "table" and type(def.class) == "string" and def.class ~= "" then
            local slot = def.slot or def.category
            if slot == "primary" or slot == "secondary" or slot == "melee" then
                pool[#pool+1] = def
            end
        end
    end
    return pool
end

local function collectLootPoints()
    local pts = {}
    local tags = {"info_player_start","info_player_deathmatch","info_player_counterterrorist","info_player_terrorist","info_player_rebel","info_player_combine","tdm_spawn","info_player_spawn"}
    for _, class in ipairs(tags) do
        for _, ent in ipairs(ents.FindByClass(class)) do
            if IsValid(ent) then pts[#pts+1] = ent:GetPos() + Vector(0,0,10) end
        end
    end
    local zone = SLOPMATCH_WZ.GetZone and SLOPMATCH_WZ.GetZone() or nil
    if zone and zone.center and zone.radius and zone.radius > 0 then
        local center = zone.center
        local r = zone.radius
        local density = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_loot_density", 1.0)
        local extra = math.Clamp(math.floor(40 * density), 10, 120)
        for i = 1, extra do
            local ang = math.random() * math.pi * 2
            local dist = math.sqrt(math.random()) * r * 0.9
            local p = center + Vector(math.cos(ang)*dist, math.sin(ang)*dist, 2000)
            local tr = util.TraceLine({start=p, endpos=p - Vector(0,0,10000), mask=MASK_SOLID_BRUSHONLY})
            if tr.Hit then pts[#pts+1] = tr.HitPos + Vector(0,0,16) end
        end
    end
    if #pts < 30 and navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
        local areas = navmesh.GetAllNavAreas() or {}
        for i = 1, math.min(#areas, 120) do
            local a = areas[math.random(#areas)]
            if IsValid(a) then pts[#pts+1] = a:GetCenter() + Vector(0,0,16) end
        end
    end
    return pts
end

local function pickRarity()
    local total = 0
    for _, k in ipairs(SLOPMATCH_WZ.Loot.RarityOrder) do total = total + (SLOPMATCH_WZ.Loot.RarityWeights[k] or 0) end
    local roll = math.random() * total
    local acc = 0
    for _, k in ipairs(SLOPMATCH_WZ.Loot.RarityOrder) do
        acc = acc + (SLOPMATCH_WZ.Loot.RarityWeights[k] or 0)
        if roll <= acc then return k end
    end
    return "common"
end

function L.BuildRandomAttachments(weaponClass)
    if not SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_loot_attachments_random", true) then return {} end
    local reg = ARC9 and (ARC9.AttachmentTable or ARC9.Attachments) or nil
    if not reg or not next(reg) then return {} end
    local swep = weapons.Get(weaponClass)
    if not swep or not swep.Attachments then return {} end
    local slots = swep.Attachments
    local slotCount = #slots
    if slotCount <= 0 then return {} end

    local function catList(v) return type(v) == "table" and v or (v and {v} or {}) end
    local function attFitsSlot(entry, slotCats)
        if not entry or not slotCats then return false end
        local sl = catList(slotCats)
        local al = catList(entry.Category)
        for _, sc in ipairs(sl) do
            if type(sc) == "string" and sc ~= "" then
                local lsc = sc:lower()
                for _, ac in ipairs(al) do
                    if type(ac) == "string" and ac:lower() == lsc then return true end
                end
            end
        end
        return false
    end
    local function isCosmetic(entry)
        local cats = catList(entry.Category)
        for _, c in ipairs(cats) do
            local lc = string.lower(tostring(c))
            if lc:find("camo",1,true) or lc:find("skin",1,true) or lc:find("charm",1,true) or lc:find("sticker",1,true) then
                return true
            end
        end
        return entry.IsSkin == true or entry.Skin == true
    end

    local indices = {}
    for i = 1, slotCount do indices[i] = i end
    for i = slotCount, 2, -1 do local j = math.random(i); indices[i], indices[j] = indices[j], indices[i] end

    local result = {}
    local cap = math.random(0, math.min(5, slotCount))
    local picked = 0
    for _, slotIdx in ipairs(indices) do
        if picked >= cap then break end
        local slot = slots[slotIdx]
        if slot and slot.Category then
            local candidates = {}
            for id, entry in pairs(reg) do
                if type(entry) == "table" and attFitsSlot(entry, slot.Category) and not isCosmetic(entry) then
                    candidates[#candidates+1] = id
                end
            end
            if #candidates > 0 then
                result[slotIdx] = candidates[math.random(#candidates)]
                picked = picked + 1
            end
        end
    end
    return result
end

function L.ApplyAttachments(wep, slotMap)
    if not IsValid(wep) or not wep.ARC9 or not wep.Attachments then return end
    if not slotMap or not next(slotMap) then return end
    local applied = false
    for slotIdx, attID in pairs(slotMap) do
        local idx = tonumber(slotIdx)
        local slot = idx and wep.Attachments[idx]
        if slot and attID and attID ~= "" then
            slot.Installed = attID
            applied = true
        end
    end
    if applied then
        if wep.PostModify then pcall(function() wep:PostModify() end)
        elseif wep.InvalidateCache then pcall(function() wep:InvalidateCache() end) end
    end
end

function L.MakeWeaponInstance(className)
    if not className or className == "" then return nil end
    local ent = ents.Create(className)
    if not IsValid(ent) then return nil end
    ent:Spawn()
    ent:Activate()
    local slotMap = L.BuildRandomAttachments(className)
    ent.WZ_Loot = true
    ent.WZ_Attachments = slotMap
    ent.WZ_AttachmentsLocked = SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_loot_attachments_locked", true)
    if ent.ARC9 and next(slotMap) ~= nil then
        timer.Simple(0, function()
            if not IsValid(ent) then return end
            L.ApplyAttachments(ent, slotMap)
        end)
    end
    return ent
end

local function SpawnNative()
    local pool = getWeaponPool()
    if #pool == 0 then dprint("No weapons in TDM_CONFIG.Weapons pool") return end
    local points = collectLootPoints()
    if #points == 0 then return end
    local density = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_loot_density", 1.0)
    local count = math.Clamp(math.floor(#points * 0.6 * density), 10, 180)
    dprint("Spawning native loot: " .. count .. " items from pool " .. #pool)
    for i = 1, count do
        local pos = points[math.random(#points)]
        local def = pool[math.random(#pool)]
        local ent = L.MakeWeaponInstance(def.class)
        if IsValid(ent) then
            ent:SetPos(pos + Vector(math.random(-20,20), math.random(-20,20), 0))
            ent:SetAngles(Angle(0, math.random(0,360), 0))
            ent.WZ_Rarity = pickRarity()
            L.Spawned[#L.Spawned+1] = ent
        end
    end
end

local function ConfigureRWCForWZ()
    if not ConVarExists("rwc_cooldown") then return false end
    local pool = getWeaponPool()
    if #pool == 0 then return false end

    -- Restrict RWC to our TDM/ARC9 weapon classes by using blacklist of everything else.
    local allowed = {}
    for _, def in ipairs(pool) do allowed[def.class] = true end

    local allWeapons = list and list.GetForEdit and list.GetForEdit("Weapon") or {}
    local blacklist = {}
    for class, data in pairs(allWeapons) do
        if not allowed[class] then blacklist[#blacklist+1] = class end
    end
    RWC_WeaponBlacklist = blacklist
    RWC_AllowedCategories = RWC_AllowedCategories or {}

    local density = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_loot_density", 1.0)
    local chests = math.Clamp(math.floor(30 * density), 10, 80)
    RunConsoleCommand("rwc_cooldown", "9999") -- we control spawning
    RunConsoleCommand("rwc_chests_min", tostring(math.max(5, math.floor(chests * 0.6))))
    RunConsoleCommand("rwc_chests_max", tostring(chests))
    RunConsoleCommand("rwc_auto_remove", "0")
    RunConsoleCommand("rwc_weapons_per_chest", "1")
    RunConsoleCommand("rwc_weapon_multiplier", "1")
    RunConsoleCommand("rwc_explosive_chests", "0")
    return true
end

local function SpawnRWC()
    if not ConfigureRWCForWZ() then
        dprint("RWC addon not available, falling back to native loot")
        SpawnNative()
        return
    end

    timer.Remove("RWC_SpawnTimer")
    -- Call global SpawnChests if present (RWC defines local; but it also creates timer which calls it)
    -- Fallback: trigger by temporarily resetting timer; better call via concommand-like hack.
    if type(SpawnChests) == "function" then
        SpawnChests()
        dprint("Spawned RWC chests via SpawnChests()")
    else
        -- RWC keeps SpawnChests local; force by kicking its timer once via a short cooldown then restoring.
        RunConsoleCommand("rwc_cooldown", "1")
        timer.Remove("RWC_SpawnTimer")
        timer.Create("RWC_SpawnTimer", 1, 1, function()
            RunConsoleCommand("rwc_cooldown", "9999")
        end)
        -- Also do native as reliable fallback so loot exists
        SpawnNative()
        dprint("RWC SpawnChests() not global; spawned native loot and nudged RWC timer")
    end
end

function L.SpawnForMatch()
    L.Cleanup()
    if not SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_loot_enabled", true) then return end

    local system = string.lower(SLOPMATCH_WZ.Cfg.GetString("slopmatch_wz_loot_system", "rwc") or "rwc")
    if system == "rwc" then
        SpawnRWC()
    else
        SpawnNative()
    end
end

hook.Add("PlayerCanPickupWeapon", "SlopmatchWZ_LootPickup", function(ply, wep)
    if not IsValid(ply) or not IsValid(wep) then return end
    if wep.WZ_Loot and wep.ARC9 and wep.WZ_Attachments and next(wep.WZ_Attachments) ~= nil then
        timer.Simple(0.1, function()
            if IsValid(wep) and wep.WZ_AttachmentsLocked then
                L.ApplyAttachments(wep, wep.WZ_Attachments)
            end
        end)
    end
end)

hook.Add("ARC9_AttachChanged", "SlopmatchWZ_LockAttachments", function(wep)
    if not IsValid(wep) or not wep.WZ_Loot or not wep.WZ_AttachmentsLocked then return end
    timer.Simple(0, function()
        if IsValid(wep) and wep.WZ_Attachments then
            L.ApplyAttachments(wep, wep.WZ_Attachments)
        end
    end)
end)
