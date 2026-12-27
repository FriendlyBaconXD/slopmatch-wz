-- Server compat: keep TDM/bots/QOL-facing globals coherent.
SLOPMATCH_WZ = SLOPMATCH_WZ or {}

SLOPMATCH_WZ.Compat = SLOPMATCH_WZ.Compat or {}

function SLOPMATCH_WZ.Compat.Log(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ] " .. tostring(msg))
    end
end

function SLOPMATCH_WZ.Compat.IsSlopmatchWZ()
    return engine.ActiveGamemode() == "slopmatch-wz"
end

-- Expose zone helper for bots/other addons.
function SlopmatchWZ_GetZone()
    return SLOPMATCH_WZ.GetZone()
end

function SlopmatchWZ_IsBRActive()
    return SLOPMATCH_WZ.IsBRActive()
end

function SlopmatchWZ_GetState()
    return SLOPMATCH_WZ.GetState()
end

-- Keep TDM_Round semantics sane for the bots addon (it checks active/warmup/waiting).
function SLOPMATCH_WZ.Compat.SyncRoundState()
    if not TDM_Round then return end
    local s = SLOPMATCH_WZ.GetState()
    if s == SLOPMATCH_WZ.STATE.LOBBY then
        TDM_Round.active = false
        TDM_Round.warmup = false
        TDM_Round.waiting = true
    elseif s == SLOPMATCH_WZ.STATE.INFIL then
        TDM_Round.active = false
        TDM_Round.warmup = true
        TDM_Round.waiting = false
    elseif s == SLOPMATCH_WZ.STATE.ACTIVE then
        TDM_Round.active = true
        TDM_Round.warmup = false
        TDM_Round.waiting = false
    elseif s == SLOPMATCH_WZ.STATE.ENDING then
        TDM_Round.active = false
        TDM_Round.warmup = false
        TDM_Round.waiting = false
    end
end

hook.Add("Initialize", "SlopmatchWZ_CompatInit", function()
    timer.Simple(0, function()
        SLOPMATCH_WZ.Compat.SyncRoundState()
        SLOPMATCH_WZ.Compat.Log("Compat initialized")
    end)
end)
