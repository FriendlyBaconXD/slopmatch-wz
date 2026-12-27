-- Server match flow (Phase 2 will implement full BR loop)
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Match = SLOPMATCH_WZ.Match or {}

function SLOPMATCH_WZ.Match.SetState(state)
    SetGlobalInt("WZ_State", state)
    if SLOPMATCH_WZ.Compat and SLOPMATCH_WZ.Compat.SyncRoundState then
        SLOPMATCH_WZ.Compat.SyncRoundState()
    end
    hook.Run("SlopmatchWZ_StateChanged", state)
end

function SLOPMATCH_WZ.Match.GetAlivePlayers()
    local out = {}
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() and not ply:IsBot() then
            -- spectator flag may be set on elimination
            local isSpec = ply:GetNWBool("TDM_Spectator", false) or ply:GetNWBool("WZ_Eliminated", false)
            if not isSpec then out[#out + 1] = ply end
        end
    end
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() and ply:IsBot() then
            local isSpec = ply:GetNWBool("TDM_Spectator", false) or ply:GetNWBool("WZ_Eliminated", false)
            if not isSpec then out[#out + 1] = ply end
        end
    end
    return out
end

function SLOPMATCH_WZ.Match.UpdateAliveCount()
    SetGlobalInt("WZ_Alive", #SLOPMATCH_WZ.Match.GetAlivePlayers())
end

hook.Add("Think", "SlopmatchWZ_AliveCount", function()
    if not SLOPMATCH_WZ._nextAliveCount or CurTime() >= SLOPMATCH_WZ._nextAliveCount then
        SLOPMATCH_WZ._nextAliveCount = CurTime() + 0.5
        SLOPMATCH_WZ.Match.UpdateAliveCount()
    end
end)
