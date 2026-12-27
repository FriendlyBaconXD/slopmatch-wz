-- ============================================================
-- Storm / zone system (Phase 3)
-- Auto-calculated from map spawns/navmesh with manual overrides.
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Zone = SLOPMATCH_WZ.Zone or {}

local Z = SLOPMATCH_WZ.Zone

Z.Active = false
Z.Center = Vector(0,0,0)
Z.Radius = 0
Z.TargetRadius = 0
Z.ShrinkStart = 0
Z.ShrinkEnd = 0
Z.Phase = 0
Z.Phases = {}

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Zone] " .. tostring(msg))
    end
end

local function GetManualCenter()
    local x = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_center_x", 0)
    local y = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_center_y", 0)
    if x == 0 and y == 0 then return nil end
    -- find ground Z
    local tr = util.TraceLine({
        start = Vector(x, y, 50000),
        endpos = Vector(x, y, -50000),
        mask = MASK_SOLID_BRUSHONLY,
    })
    local z = tr.Hit and tr.HitPos.z or 0
    return Vector(x, y, z)
end

local function CollectPoints()
    local pts = {}
    local tags = {"info_player_start","info_player_deathmatch","info_player_counterterrorist","info_player_terrorist","info_player_rebel","info_player_combine","tdm_spawn","info_player_spawn"}
    for _, class in ipairs(tags) do
        for _, ent in ipairs(ents.FindByClass(class)) do
            if IsValid(ent) then pts[#pts+1] = ent:GetPos() end
        end
    end
    if #pts == 0 and navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
        for _, area in ipairs(navmesh.GetAllNavAreas() or {}) do
            if IsValid(area) then
                pts[#pts+1] = area:GetCenter()
                if #pts > 400 then break end
            end
        end
    end
    return pts
end

function Z.ComputeAuto()
    local pts = CollectPoints()
    if #pts == 0 then
        return Vector(0,0,0), 5000
    end

    local minx, miny, maxx, maxy = pts[1].x, pts[1].y, pts[1].x, pts[1].y
    local sum = Vector(0,0,0)
    for _, p in ipairs(pts) do
        if p.x < minx then minx = p.x end
        if p.x > maxx then maxx = p.x end
        if p.y < miny then miny = p.y end
        if p.y > maxy then maxy = p.y end
        sum = sum + p
    end
    local avg = sum / #pts

    -- Center: average, but can be biased; clamp inside bounds.
    local cx = (minx + maxx) / 2
    local cy = (miny + maxy) / 2
    local center = Vector(cx, cy, avg.z)

    local manual = GetManualCenter()
    if manual then center = manual end

    local maxDist = 0
    for _, p in ipairs(pts) do
        local d = Vector(p.x - center.x, p.y - center.y, 0):Length()
        if d > maxDist then maxDist = d end
    end

    local radius = math.max(1500, maxDist + 600)
    local manualR = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_radius", 0)
    if manualR > 0 then radius = manualR end

    return center, radius
end

function Z.BuildPhases(startRadius)
    local n = math.max(3, SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_zone_phases", 6))
    local holdBase = math.max(10, SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_hold", 25))
    local shrinkBase = math.max(10, SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_shrink", 45))
    local phases = {}
    local r = startRadius
    for i = 1, n do
        local hold = holdBase + math.max(0, (n - i)) * 3
        local shrink = shrinkBase
        local target = (i == n) and 150 or math.max(250, r * 0.6)
        phases[#phases+1] = {
            hold = hold,
            shrink = shrink,
            from = r,
            to = target,
            damage = 1 + i * 1.5,
        }
        r = target
    end
    return phases
end

function Z.SetupForMatch()
    local center, radius = Z.ComputeAuto()
    Z.Center = center
    Z.Radius = radius
    Z.TargetRadius = radius
    Z.Phase = 0
    Z.Active = false
    Z.Phases = Z.BuildPhases(radius)

    SetGlobalVector("WZ_ZoneCenter", Z.Center)
    SetGlobalFloat("WZ_ZoneRadius", Z.Radius)
    SetGlobalFloat("WZ_ZoneTargetRadius", Z.Radius)
    SetGlobalFloat("WZ_ZoneShrinkEnd", 0)
    SetGlobalInt("WZ_ZonePhase", 0)

    dprint(string.format("Setup center=%s radius=%.0f phases=%d", tostring(center), radius, #Z.Phases))
end

function Z.Start()
    if Z.Radius <= 0 then Z.SetupForMatch() end
    Z.Active = true
    Z.Phase = 0
    Z.NextPhaseAt = CurTime() + 15 -- grace before first shrink
    Z.Shrinking = false
    SetGlobalFloat("WZ_ZoneNextPhase", Z.NextPhaseAt)
    dprint("Zone started")
end

function Z.Stop()
    Z.Active = false
end

function Z.StartPhase(i)
    local p = Z.Phases[i]
    if not p then Z.Stop() return end
    Z.Phase = i
    Z.Shrinking = true
    Z.ShrinkStart = CurTime()
    Z.ShrinkEnd = CurTime() + p.shrink
    Z.RadiusAtShrinkStart = Z.Radius
    Z.TargetRadius = p.to
    Z.CurrentDamage = p.damage

    SetGlobalInt("WZ_ZonePhase", i)
    SetGlobalFloat("WZ_ZoneShrinkEnd", Z.ShrinkEnd)
    SetGlobalFloat("WZ_ZoneTargetRadius", Z.TargetRadius)
    dprint("Phase " .. i .. " shrink to " .. math.floor(p.to))
end

function Z.Think()
    if not Z.Active then return end
    if not SLOPMATCH_WZ.Match or not SLOPMATCH_WZ.Match.IsActive() then return end

    local now = CurTime()
    if Z.Shrinking then
        local dur = math.max(0.1, Z.ShrinkEnd - Z.ShrinkStart)
        local frac = math.Clamp((now - Z.ShrinkStart) / dur, 0, 1)
        Z.Radius = Lerp(frac, Z.RadiusAtShrinkStart or Z.Radius, Z.TargetRadius)
        SetGlobalFloat("WZ_ZoneRadius", Z.Radius)
        if frac >= 1 then
            Z.Shrinking = false
            Z.Radius = Z.TargetRadius
            local nextPhase = Z.Phase + 1
            local p = Z.Phases[nextPhase]
            if p then
                Z.NextPhaseAt = now + p.hold
                SetGlobalFloat("WZ_ZoneNextPhase", Z.NextPhaseAt)
            else
                Z.Active = false
            end
        end
    else
        if Z.NextPhaseAt and now >= Z.NextPhaseAt then
            local nextPhase = Z.Phase + 1
            if Z.Phases[nextPhase] then
                Z.StartPhase(nextPhase)
            else
                Z.Active = false
            end
        end
    end
end

function Z.DamageTick()
    if not SLOPMATCH_WZ.Match or not SLOPMATCH_WZ.Match.IsActive() then return end
    if Z.Radius <= 0 then return end

    local dmg = Z.CurrentDamage or SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_zone_damage", 2)
    for _, ply in ipairs(player.GetAll()) do
        if not IsValid(ply) or not ply:Alive() then continue end
        if ply:GetNWBool("WZ_Eliminated", false) then continue end
        if ply:GetNWBool("WZ_InGulag", false) then continue end
        local pos = ply:GetPos()
        local d2 = Vector(pos.x - Z.Center.x, pos.y - Z.Center.y, 0):LengthSqr()
        if d2 > (Z.Radius * Z.Radius) then
            local d = DamageInfo()
            d:SetDamage(dmg)
            d:SetDamageType(DMG_GENERIC)
            d:SetAttacker(game.GetWorld())
            d:SetInflictor(game.GetWorld())
            ply:TakeDamageInfo(d)
            ply:SetNWBool("WZ_InStorm", true)
        else
            ply:SetNWBool("WZ_InStorm", false)
        end
    end
end

hook.Add("Think", "SlopmatchWZ_ZoneThink", function()
    if not Z._nextThink or CurTime() >= Z._nextThink then
        Z._nextThink = CurTime() + 0.25
        Z.Think()
    end
end)

timer.Create("SlopmatchWZ_ZoneDamage", 1, 0, function()
    Z.DamageTick()
end)
