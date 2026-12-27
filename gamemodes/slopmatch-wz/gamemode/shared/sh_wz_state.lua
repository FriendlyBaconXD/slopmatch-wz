-- Shared BR state / enums
SLOPMATCH_WZ = SLOPMATCH_WZ or {}

SLOPMATCH_WZ.STATE = {
    LOBBY   = 0,
    INFIL   = 1,
    ACTIVE  = 2,
    GULAG   = 3, -- match-level flag; individual players may be in gulag while ACTIVE
    ENDING  = 4,
}

SLOPMATCH_WZ.StateNames = {
    [0] = "LOBBY",
    [1] = "INFIL",
    [2] = "ACTIVE",
    [3] = "GULAG",
    [4] = "ENDING",
}

function SLOPMATCH_WZ.GetState()
    return GetGlobalInt("WZ_State", SLOPMATCH_WZ.STATE.LOBBY)
end

function SLOPMATCH_WZ.GetStateName()
    return SLOPMATCH_WZ.StateNames[SLOPMATCH_WZ.GetState()] or "UNKNOWN"
end

function SLOPMATCH_WZ.IsBRActive()
    local s = SLOPMATCH_WZ.GetState()
    return s == SLOPMATCH_WZ.STATE.INFIL or s == SLOPMATCH_WZ.STATE.ACTIVE
end

function SLOPMATCH_WZ.IsMatchLive()
    return SLOPMATCH_WZ.GetState() == SLOPMATCH_WZ.STATE.ACTIVE
end

function SLOPMATCH_WZ.GetAliveCount()
    return GetGlobalInt("WZ_Alive", 0)
end

function SLOPMATCH_WZ.GetZone()
    return {
        center = GetGlobalVector("WZ_ZoneCenter", Vector(0, 0, 0)),
        radius = GetGlobalFloat("WZ_ZoneRadius", 0),
        targetRadius = GetGlobalFloat("WZ_ZoneTargetRadius", 0),
        shrinkEnd = GetGlobalFloat("WZ_ZoneShrinkEnd", 0),
        phase = GetGlobalInt("WZ_ZonePhase", 0),
    }
end
