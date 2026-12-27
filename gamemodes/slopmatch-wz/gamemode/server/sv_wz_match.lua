-- ============================================================
-- Match flow (Phase 2)
-- Lobby -> Infil -> Active -> Ending -> Lobby
-- Solo v1. Built off TDM round semantics for bot/addon compat.
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Match = SLOPMATCH_WZ.Match or {}

local M = SLOPMATCH_WZ.Match

M.Alive = M.Alive or {}      -- [steamid64] = true
M.Eliminated = M.Eliminated or {}
M.Placements = M.Placements or {}
M.NextPlacement = M.NextPlacement or 0
M.MatchId = M.MatchId or 0

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Match] " .. tostring(msg))
    end
end

function M.SetState(state)
    SetGlobalInt("WZ_State", state)
    if SLOPMATCH_WZ.Compat and SLOPMATCH_WZ.Compat.SyncRoundState then
        SLOPMATCH_WZ.Compat.SyncRoundState()
    end
    dprint("State -> " .. (SLOPMATCH_WZ.StateNames[state] or tostring(state)))
    hook.Run("SlopmatchWZ_StateChanged", state)
end

function M.GetState()
    return SLOPMATCH_WZ.GetState()
end

function M.IsLive()
    local s = M.GetState()
    return s == SLOPMATCH_WZ.STATE.ACTIVE or s == SLOPMATCH_WZ.STATE.INFIL
end

function M.IsActive()
    return M.GetState() == SLOPMATCH_WZ.STATE.ACTIVE
end

function M.GetAlivePlayers()
    local out = {}
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and ply:Alive() and ply:GetNWBool("WZ_Eliminated", false) == false and ply:GetNWBool("TDM_Spectator", false) == false then
            out[#out + 1] = ply
        end
    end
    return out
end

function M.UpdateAliveCount()
    local alive = M.GetAlivePlayers()
    SetGlobalInt("WZ_Alive", #alive)
    return #alive
end

local function sid(ply)
    if not IsValid(ply) then return nil end
    if ply:IsBot() then return "BOT_" .. ply:EntIndex() end
    return ply:SteamID64()
end

function M.ResetMatchData()
    M.Alive = {}
    M.Eliminated = {}
    M.Placements = {}
    M.MatchId = (M.MatchId or 0) + 1
    SetGlobalInt("WZ_MatchId", M.MatchId)
    SetGlobalInt("WZ_Alive", 0)
    SetGlobalString("WZ_Winner", "")
end

function M.BroadcastChat(msg)
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            ply:ChatPrint("[WZ] " .. msg)
        end
    end
    print("[Slopmatch WZ] " .. msg)
end

function M.CountEligible()
    local n = 0
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) and (ply:IsBot() or ply:Team() == 1 or ply:Team() == 2) then
            -- humans must have made team choice? for BR solos we treat team 1/2 as participants
            n = n + 1
        end
    end
    -- fallback: count all connected players
    if n == 0 then
        for _, ply in ipairs(player.GetAll()) do
            if IsValid(ply) then n = n + 1 end
        end
    end
    return n
end

function M.EnsureBots()
    if not SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_bot_fill", true) then return end

    local target = math.Clamp(SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_bot_count", 18), 2, 64)
    local minPlayers = math.max(2, SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_min_players", 2))
    target = math.max(target, minPlayers)

    local humans = 0
    local currentBots = 0
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) then
            if p:IsBot() then currentBots = currentBots + 1 else humans = humans + 1 end
        end
    end

    local wantBots = math.max(0, target - humans)
    local need = wantBots - currentBots
    if need <= 0 then return end

    -- Make sure bot addon allows enough bots for BR.
    local maxC = GetConVar("tdm_bots_max")
    if maxC and maxC:GetInt() < wantBots then
        RunConsoleCommand("tdm_bots_max", tostring(wantBots))
    end
    RunConsoleCommand("tdm_bots_enabled", "1")

    -- Prefer the Slopmatch bots addon command if available.
    if TDMBots or file.Exists("lua/aislopmatch_bots/bot_core.lua", "GAME") then
        local maxBots = GetConVar("tdm_bots_max") and GetConVar("tdm_bots_max"):GetInt() or 0
        if maxBots > 0 and currentBots >= maxBots then
            dprint("Bot fill skipped: tdm_bots_max reached (" .. maxBots .. ")")
            return
        end
        local canAdd = need
        if maxBots > 0 then canAdd = math.min(need, math.max(0, maxBots - currentBots)) end
        local toAdd = canAdd
        if toAdd > 0 then
            local remaining = toAdd
            while remaining > 0 do
                local chunk = math.min(remaining, 10)
                game.ConsoleCommand("tdmbot " .. chunk .. "\n")
                remaining = remaining - chunk
            end
            dprint("Requested bot fill: +" .. toAdd .. " (humans=" .. humans .. " bots=" .. currentBots .. " target=" .. target .. ")")
        end
        return
    end

    -- Fallback: native bots (limited)
    for i = 1, math.min(need, 32) do
        player.CreateNextBot("WZ Bot " .. (currentBots + i))
    end
end

function M.MarkParticipant(ply)
    if not IsValid(ply) then return end
    local id = sid(ply)
    if not id then return end
    M.Alive[id] = true
    M.Eliminated[id] = nil
    ply:SetNWBool("WZ_Eliminated", false)
    ply:SetNWBool("WZ_InGulag", false)
    ply:SetNWBool("WZ_GulagUsed", false)
    ply:SetNWInt("WZ_Placement", 0)
end

function M.MarkEliminated(ply, reason)
    if not IsValid(ply) then return end
    local id = sid(ply)
    if not id or M.Eliminated[id] then return end
    M.Alive[id] = nil
    M.Eliminated[id] = true

    local placement = math.max(1, M.NextPlacement)
    M.NextPlacement = M.NextPlacement - 1
    M.Placements[id] = placement
    ply:SetNWBool("WZ_Eliminated", true)
    ply:SetNWInt("WZ_Placement", placement)

    hook.Run("SlopmatchWZ_PlayerEliminated", ply, placement, reason or "eliminated")
    dprint("Eliminated " .. ply:Nick() .. " (#" .. placement .. ", " .. tostring(reason) .. ")")

    M.UpdateAliveCount()
    M.CheckWin()
end

function M.GetAliveList()
    local out = {}
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            local id = sid(ply)
            if id and M.Alive[id] and not ply:GetNWBool("WZ_Eliminated", false) then
                out[#out + 1] = ply
            end
        end
    end
    return out
end

function M.CheckWin()
    if M.GetState() ~= SLOPMATCH_WZ.STATE.ACTIVE then return end
    local alive = M.GetAliveList()
    if #alive > 1 then return end

    local winner = alive[1]
    if IsValid(winner) then
        M.EndMatch(winner)
    else
        M.EndMatch(nil)
    end
end

function M.CleanupMatchEntities()
    for _, ent in ipairs(ents.GetAll()) do
        if not IsValid(ent) then continue end
        local c = ent:GetClass()
        if string.StartWith(c, "wz_loot_") or c == "slopmatch_wz_loot" then
            ent:Remove()
        end
    end
    if SLOPMATCH_WZ.Loot and SLOPMATCH_WZ.Loot.Cleanup then
        SLOPMATCH_WZ.Loot.Cleanup()
    end
end

function M.EndMatch(winner)
    if M.GetState() == SLOPMATCH_WZ.STATE.ENDING or M.GetState() == SLOPMATCH_WZ.STATE.LOBBY then return end
    M.SetState(SLOPMATCH_WZ.STATE.ENDING)

    local winnerName = IsValid(winner) and winner:Nick() or "No one"
    SetGlobalString("WZ_Winner", winnerName)
    if IsValid(winner) then
        local id = sid(winner)
        if id then M.Placements[id] = 1; winner:SetNWInt("WZ_Placement", 1) end
    end

    M.BroadcastChat("Winner: " .. winnerName .. "!")
    hook.Run("SlopmatchWZ_MatchEnded", winner)

    timer.Remove("SlopmatchWZ_LobbyCountdown")
    timer.Remove("SlopmatchWZ_WinCheck")

    timer.Simple(10, function()
        M.StartLobby()
    end)
end

function M.StartLobby()
    timer.Remove("SlopmatchWZ_LobbyCountdown")
    timer.Remove("SlopmatchWZ_WinCheck")
    M.CleanupMatchEntities()
    M.ResetMatchData()
    M.SetState(SLOPMATCH_WZ.STATE.LOBBY)

    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            ply:SetNWBool("WZ_Eliminated", false)
            ply:SetNWBool("WZ_InGulag", false)
            ply:SetNWBool("WZ_GulagUsed", false)
            ply:SetNWInt("WZ_Placement", 0)
            ply:Freeze(false)
            -- put them into a ready-ish state; base TDM will handle team select
            if ply:IsBot() then
                if ply:Team() ~= 1 and ply:Team() ~= 2 then
                    ply:SetTeam(1)
                end
                ply:Spawn()
            end
        end
    end

    M.BroadcastChat("Lobby. Waiting for players...")
    M.BeginLobbyCountdown()
end

function M.BeginLobbyCountdown()
    timer.Remove("SlopmatchWZ_LobbyCountdown")
    local t = math.max(5, SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_countdown", 15))
    SetGlobalInt("WZ_Countdown", t)

    timer.Create("SlopmatchWZ_LobbyCountdown", 1, t, function()
        if M.GetState() ~= SLOPMATCH_WZ.STATE.LOBBY then timer.Remove("SlopmatchWZ_LobbyCountdown") return end
        local left = (timer.RepsLeft("SlopmatchWZ_LobbyCountdown") or 0)
        SetGlobalInt("WZ_Countdown", left)

        M.EnsureBots()
        local have = #player.GetAll()
        local minPlayers = math.max(2, SLOPMATCH_WZ.Cfg.GetInt("slopmatch_wz_min_players", 2))
        if have < minPlayers then
            -- keep waiting, reset countdown
            SetGlobalInt("WZ_Countdown", t)
            timer.Adjust("SlopmatchWZ_LobbyCountdown", 1, t, nil)
            return
        end

        if left <= 0 then
            M.StartInfil()
        end
    end)
end

function M.StartInfil()
    if M.GetState() ~= SLOPMATCH_WZ.STATE.LOBBY then return end
    timer.Remove("SlopmatchWZ_LobbyCountdown")
    M.ResetMatchData()
    M.CleanupMatchEntities()

    M.EnsureBots()
    timer.Simple(1, function()
        if M.GetState() ~= SLOPMATCH_WZ.STATE.LOBBY and M.GetState() ~= SLOPMATCH_WZ.STATE.INFIL then return end
        M.BeginMatchForReal()
    end)
end

function M.BeginMatchForReal()
    local participants = {}
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            -- ensure on a real team
            if ply:Team() ~= 1 and ply:Team() ~= 2 then
                ply:SetTeam(1)
            end
            table.insert(participants, ply)
        end
    end

    if #participants < 1 then
        M.StartLobby()
        return
    end

    M.NextPlacement = #participants
    for _, ply in ipairs(participants) do
        M.MarkParticipant(ply)
        ply:Freeze(false)
        if not ply:Alive() then
            ply:Spawn()
        end
    end

    M.SetState(SLOPMATCH_WZ.STATE.INFIL)
    M.UpdateAliveCount()
    M.BroadcastChat("Match starting! Players: " .. #participants)

    if SLOPMATCH_WZ.Zone and SLOPMATCH_WZ.Zone.SetupForMatch then
        SLOPMATCH_WZ.Zone.SetupForMatch()
    end
    if SLOPMATCH_WZ.Loot and SLOPMATCH_WZ.Loot.SpawnForMatch then
        SLOPMATCH_WZ.Loot.SpawnForMatch()
    end

    if SLOPMATCH_WZ.Spawn and SLOPMATCH_WZ.Spawn.StartInfil then
        SLOPMATCH_WZ.Spawn.StartInfil(participants)
    else
        M.StartActive()
    end
end

function M.StartActive()
    if M.GetState() == SLOPMATCH_WZ.STATE.ACTIVE then return end
    M.SetState(SLOPMATCH_WZ.STATE.ACTIVE)
    M.UpdateAliveCount()
    M.BroadcastChat("Fight!")

    if SLOPMATCH_WZ.Zone and SLOPMATCH_WZ.Zone.Start then
        SLOPMATCH_WZ.Zone.Start()
    end

    timer.Create("SlopmatchWZ_WinCheck", 2, 0, function()
        if M.GetState() ~= SLOPMATCH_WZ.STATE.ACTIVE then return end
        M.UpdateAliveCount()
        M.CheckWin()
    end)
end

hook.Add("PlayerDisconnected", "SlopmatchWZ_Disconnect", function(ply)
    if not M.IsLive() then return end
    local id = sid(ply)
    if id and M.Alive[id] then
        M.Alive[id] = nil
        M.Eliminated[id] = true
        M.NextPlacement = math.max(1, M.NextPlacement - 1)
        M.UpdateAliveCount()
        timer.Simple(0, function() M.CheckWin() end)
    end
end)

hook.Add("InitPostEntity", "SlopmatchWZ_AutoStartLobby", function()
    timer.Simple(2, function()
        if SLOPMATCH_WZ.Compat and SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then
            M.StartLobby()
        end
    end)
end)

hook.Add("PostCleanupMap", "SlopmatchWZ_CleanupRestart", function()
    timer.Simple(1, function()
        if SLOPMATCH_WZ.Compat and SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then
            M.StartLobby()
        end
    end)
end)

concommand.Add("slopmatch_wz_start", function(ply)
    if IsValid(ply) and not ply:IsAdmin() then return end
    if SLOPMATCH_WZ.Match then SLOPMATCH_WZ.Match.StartInfil() end
end)

concommand.Add("slopmatch_wz_lobby", function(ply)
    if IsValid(ply) and not ply:IsAdmin() then return end
    if SLOPMATCH_WZ.Match then SLOPMATCH_WZ.Match.StartLobby() end
end)

concommand.Add("slopmatch_wz_end", function(ply)
    if IsValid(ply) and not ply:IsAdmin() then return end
    if SLOPMATCH_WZ.Match then SLOPMATCH_WZ.Match.EndMatch(nil) end
end)

