-- ============================================================
-- Bot BR driving + hooks (Phase 5)
-- Works alongside AI Slopmatch Bots (TDMBots) without modifying it.
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Bots = SLOPMATCH_WZ.Bots or {}

local B = SLOPMATCH_WZ.Bots

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Bots] " .. tostring(msg))
    end
end

function B.GetSafePointFor(bot)
    local zone = SLOPMATCH_WZ.GetZone()
    if not zone or zone.radius <= 0 then return nil end
    local center = zone.center
    local radius = math.max(200, zone.radius * 0.55)
    for i = 1, 8 do
        local ang = math.random() * math.pi * 2
        local dist = math.random() * radius
        local p = Vector(center.x + math.cos(ang) * dist, center.y + math.sin(ang) * dist, center.z + 32)
        local tr = util.TraceLine({start = p + Vector(0,0,2000), endpos = p - Vector(0,0,10000), mask = MASK_SOLID_BRUSHONLY})
        if tr.Hit then return tr.HitPos + Vector(0,0,16) end
    end
    return center + Vector(0,0,32)
end

function B.IsOutsideZone(pos)
    local zone = SLOPMATCH_WZ.GetZone()
    if not zone or zone.radius <= 0 then return false end
    local c = Vector(zone.center.x, zone.center.y, 0)
    local p = Vector(pos.x, pos.y, 0)
    return p:DistToSqr(c) > ((zone.radius * 0.92) * (zone.radius * 0.92))
end

function B.FindNearbyLoot(bot, radius)
    radius = radius or 1200
    local best, bestDist
    local r2 = radius * radius
    for _, ent in ipairs(ents.GetAll()) do
        if not IsValid(ent) then continue end
        if not ent:IsWeapon() then continue end
        if IsValid(ent:GetOwner()) then continue end
        local cls = ent:GetClass()
        -- skip skydiving/parachute
        if cls == "voskydiving" or cls == "ventparachute" then continue end
        local d2 = bot:GetPos():DistToSqr(ent:GetPos())
        if d2 < r2 and (not bestDist or d2 < bestDist) then
            -- don't try to pick up if bot already has same class
            if not bot:HasWeapon(cls) then
                best = ent
                bestDist = d2
            end
        end
    end
    return best
end

function B.ShouldSeekLoot(bot, bd)
    if not IsValid(bot) then return false end
    local weps = bot:GetWeapons() or {}
    local hasPrimary = false
    for _, w in ipairs(weps) do
        if IsValid(w) then
            local cls = w:GetClass()
            if cls ~= "weapon_fists" and cls ~= "weapon_pistol" and cls ~= "voskydiving" and cls ~= "ventparachute" then
                hasPrimary = true
                break
            end
        end
    end
    return not hasPrimary
end

function B.DriveBot(bot, bd)
    if not IsValid(bot) or not bot:IsBot() or not bot:Alive() then return end
    if not SLOPMATCH_WZ.Match or not SLOPMATCH_WZ.Match.IsActive() then return end
    if bot:GetNWBool("WZ_Eliminated", false) or bot:GetNWBool("WZ_InGulag", false) then return end

    local now = CurTime()
    if (bd._wzNext or 0) > now then return end
    bd._wzNext = now + math.Rand(0.8, 1.6)

    -- Hook: allow external override
    local override = hook.Run("SlopmatchWZ_BotPickGoal", bot, bd)
    if isvector(override) then
        bd.goal = override
        return
    end

    local outside = B.IsOutsideZone(bot:GetPos())
    local shouldLoot = hook.Run("SlopmatchWZ_BotShouldLoot", bot, bd)
    if shouldLoot == nil then shouldLoot = B.ShouldSeekLoot(bot, bd) end

    if outside then
        local safe = B.GetSafePointFor(bot)
        if safe then
            bd.goal = safe
            bd.state = "wz_zone"
            bd._wzMode = "zone"
            return
        end
    end

    -- In storm soon? (if near edge) move inward
    local zone = SLOPMATCH_WZ.GetZone()
    if zone and zone.radius > 0 then
        local center2 = Vector(zone.center.x, zone.center.y, bot:GetPos().z)
        local dist = bot:GetPos():Distance(center2)
        if dist > zone.radius * 0.80 then
            -- bias toward center
            if math.random() < 0.35 then
                bd.goal = center2 + Vector(math.random(-400,400), math.random(-400,400), 0)
                bd._wzMode = "zone_bias"
                return
            end
        end
    end

    if shouldLoot then
        local loot = B.FindNearbyLoot(bot, 1800)
        if IsValid(loot) then
            bd.goal = loot:GetPos()
            bd._wzMode = "loot"
            return
        end
    end

    -- If no target and no goal, nudge toward zone center occasionally
    if not IsValid(bd.target) and (not bd.goal or bot:GetPos():DistToSqr(bd.goal) < 2500) then
        local safe = B.GetSafePointFor(bot)
        if safe then bd.goal = safe; bd._wzMode = "roam" end
    end
end

hook.Add("Think", "SlopmatchWZ_BotBRDrive", function()
    if not SLOPMATCH_WZ.Match or not SLOPMATCH_WZ.Match.IsActive() then return end
    if not TDMBots then return end

    local now = CurTime()
    if (B._nextThink or 0) > now then return end
    B._nextThink = now + 0.25

    for bot, bd in pairs(TDMBots) do
        if IsValid(bot) and bd then
            B.DriveBot(bot, bd)
        end
    end
end)

-- Exposed global helpers
function SlopmatchWZ_GetBotZoneGoal(bot)
    return B.GetSafePointFor(bot)
end

function SlopmatchWZ_BotIsOutsideZone(bot)
    if not IsValid(bot) then return false end
    return B.IsOutsideZone(bot:GetPos())
end
