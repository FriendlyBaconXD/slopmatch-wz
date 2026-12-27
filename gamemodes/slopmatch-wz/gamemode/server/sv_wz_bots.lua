-- Bot BR driving + hooks (Phase 5)
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Bots = SLOPMATCH_WZ.Bots or {}

-- Hooks other addons (or bot patches) can use:
-- hook.Run("SlopmatchWZ_BotPickGoal", bot, bd) -> Vector|nil
-- hook.Run("SlopmatchWZ_BotShouldLoot", bot, bd) -> bool

function SLOPMATCH_WZ.Bots.GetSafePointFor(bot)
    local zone = SLOPMATCH_WZ.GetZone()
    if not zone or zone.radius <= 0 then return nil end
    local center = zone.center
    local ang = math.random() * math.pi * 2
    local dist = math.random() * math.max(0, zone.radius * 0.6)
    return center + Vector(math.cos(ang) * dist, math.sin(ang) * dist, 0)
end

function SLOPMATCH_WZ.Bots.IsOutsideZone(pos)
    local zone = SLOPMATCH_WZ.GetZone()
    if not zone or zone.radius <= 0 then return false end
    local c = Vector(zone.center.x, zone.center.y, 0)
    local p = Vector(pos.x, pos.y, 0)
    return p:DistToSqr(c) > (zone.radius * zone.radius)
end
