-- ============================================================
-- Spawn / infil / elimination / spectator routing (Phase 2)
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Spawn = SLOPMATCH_WZ.Spawn or {}

local S = SLOPMATCH_WZ.Spawn
local M = SLOPMATCH_WZ.Match

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Spawn] " .. tostring(msg))
    end
end

function S.GetGroundSpawns()
    local tags = {
        "info_player_start",
        "info_player_deathmatch",
        "info_player_counterterrorist",
        "info_player_terrorist",
        "info_player_rebel",
        "info_player_combine",
        "tdm_spawn",
    }
    local out = {}
    for _, class in ipairs(tags) do
        for _, ent in ipairs(ents.FindByClass(class)) do
            if IsValid(ent) then out[#out + 1] = ent end
        end
    end
    return out
end

function S.GetRandomGroundPos()
    local spawns = S.GetGroundSpawns()
    if #spawns > 0 then
        return spawns[math.random(#spawns)]:GetPos() + Vector(0, 0, 8)
    end
    -- fallback: map center-ish
    local zone = SLOPMATCH_WZ.GetZone and SLOPMATCH_WZ.GetZone() or nil
    if zone and zone.center and zone.center ~= Vector(0,0,0) then
        return zone.center + Vector(0, 0, 64)
    end
    return Vector(0, 0, 128)
end

function S.StartInfil(participants)
    local useInfil = SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_infil_enabled", true)
    local hasInfil = useInfil and S.HasInfilAddon() and S.HasInfilPath()
    local forceCinematic = SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_infil_cinematic", false)

    -- Default to reliable drop+skydive (uses infil addon SWEPs when present).
    -- Cinematic 4-player-style plane path is opt-in because the upstream addon
    -- is designed around a small cutscene flow.
    if hasInfil and forceCinematic then
        local ok = S.StartInfilAddon(participants)
        if ok then
            timer.Simple(20, function()
                if M and M.GetState() == SLOPMATCH_WZ.STATE.INFIL then
                    M.StartActive()
                end
            end)
            return
        end
    end

    if hasInfil then
        M.BroadcastChat("Air infil: skydiving drop (infil addon detected).")
    elseif useInfil and not S.HasInfilAddon() then
        M.BroadcastChat("Infil addon not detected; using fallback drop.")
    elseif useInfil and not S.HasInfilPath() then
        M.BroadcastChat("No infil plane path for this map; using fallback drop.")
    end

    S.StartFallbackDrop(participants)
end

function S.HasInfilAddon()
    -- SWEPs / global markers from 2635378860
    return weapons.GetStored("voskydiving") ~= nil or util.NetworkStringToID("ventwarzonestart") ~= 0
end

function S.HasInfilPath()
    if istable(ventwarzoneplanedefault) then
        local v = ventwarzoneplanedefault
        if (tonumber(v[1]) or 0) ~= 0 or (tonumber(v[2]) or 0) ~= 0 or (tonumber(v[3]) or 0) ~= 0 then
            return true
        end
    end
    local f = "vent/ventwarzoneplane_" .. game.GetMap() .. ".txt"
    return file.Exists(f, "DATA")
end

function S.StartInfilAddon(participants)
    -- The infil addon only supports 4 named players via 0introstart.
    -- For BR we drive all players into the same infil state directly.
    -- This reuses its NW2 vars and skydive weapon flow.
    if not istable(ventwarzoneplanedefault) then return false end
    local v = ventwarzoneplanedefault
    local sx, sy, sz = tonumber(v[1]) or 0, tonumber(v[2]) or 0, tonumber(v[3]) or 0
    local ex, ey, ez = tonumber(v[4]) or 0, tonumber(v[5]) or 0, tonumber(v[6]) or 0
    if sx == 0 and sy == 0 and sz == 0 then return false end

    local startPos = Vector(sx, sy, sz)
    local endPos = Vector(ex, ey, ez)
    local dir = (endPos - startPos)
    local len = dir:Length()
    if len < 1 then dir = Vector(1,0,0) len = 1 end
    dir:Normalize()

    -- Setup plane globals the client addon expects
    _G.vowarzonenumbah = math.Round(CurTime() + 16.5, 0)
    for i, ply in ipairs(participants) do
        if not IsValid(ply) or not ply:Alive() then continue end
        ply:SetNW2Float("vowarzonenumbah", _G.vowarzonenumbah)
        ply:SetNW2Float("voplanenumber", startPos.y)
        ply.vowarzoneenabled = true
        ply.vowarzoneforcejump = false
        ply.voblockparachute = true
        ply:SetColor(Color(0,0,0,0))
        ply:SetRenderMode(RENDERMODE_TRANSCOLOR)
        ply:GodEnable()
        ply:StripWeapons()
        ply:StripAmmo()
        -- position along start plane line (spread out)
        local spread = (i - (#participants/2)) * 80
        local right = dir:Cross(Vector(0,0,1)):GetNormalized()
        local pos = startPos + right * spread
        ply:SetPos(pos)
        ply:SetEyeAngles((endPos - startPos):Angle())
    end

    -- Tell clients (use addon's net messages so its visuals kick in)
    if util.NetworkStringToID("ventwarzonestart") ~= 0 then
        local plys = {}
        for _, ply in ipairs(participants) do if IsValid(ply) then plys[#plys+1] = ply:EntIndex() end end
        net.Start("ventwarzonestart")
            net.WriteTable(plys)
        net.Send(participants)
    end
    if util.NetworkStringToID("ventwarzoneothers") ~= 0 then
        local plys = {}
        for _, ply in ipairs(participants) do if IsValid(ply) then plys[#plys+1] = ply:EntIndex() end end
        for _, ply in ipairs(player.GetAll()) do
            if IsValid(ply) and not table.HasValue(participants, ply) then
                net.Start("ventwarzoneothers")
                    net.WriteBool(true)
                    net.WriteTable(plys)
                net.Send(ply)
            end
        end
    end
    if util.NetworkStringToID("ventwarzoneplanestart") ~= 0 then
        timer.Simple(0.1, function()
            net.Start("ventwarzoneplanestart")
                net.WriteBool(true)
            net.Broadcast()
        end)
    end

    -- Release/give skydiving after intro delay
    timer.Simple(18, function()
        for _, ply in ipairs(participants) do
            if not IsValid(ply) then continue end
            ply:SetColor(Color(255,255,255,255))
            ply:SetRenderMode(RENDERMODE_NORMAL)
            ply:GodDisable()
            ply.voblockparachute = false
            ply.vowarzoneenabled = false
            if not ply:Alive() then continue end
            -- ensure they have skydiving weapon if available
            if weapons.GetStored("voskydiving") then
                local swep = ply:Give("voskydiving")
                if IsValid(swep) then ply:SelectWeapon("voskydiving") end
            end
        end
        if M and M.GetState() == SLOPMATCH_WZ.STATE.INFIL then
            M.StartActive()
        end
    end)

    -- Failsafe: if they don't jump, force drop
    timer.Simple(30, function()
        for _, ply in ipairs(participants) do
            if not IsValid(ply) then continue end
            if ply.vowarzoneenabled then
                ply.vowarzoneenabled = false
                ply.voblockparachute = false
                ply:SetColor(Color(255,255,255,255))
                ply:SetRenderMode(RENDERMODE_NORMAL)
                ply:GodDisable()
            end
        end
    end)

    return true
end

function S.StartFallbackDrop(participants)
    -- Simple FN-style fallback: spawn high above zone center along a line, give skydiving.
    local zone = SLOPMATCH_WZ.GetZone and SLOPMATCH_WZ.GetZone() or nil
    local center = (zone and zone.center and zone.center ~= Vector(0,0,0)) and zone.center or S.GetRandomGroundPos()
    local radius = (zone and zone.radius and zone.radius > 0) and zone.radius or 4000
    local startPos = center + Vector(-radius, 0, 5000)
    local endPos   = center + Vector(radius, 0, 5000)
    local dir = (endPos - startPos); dir:Normalize()
    local right = dir:Cross(Vector(0,0,1)):GetNormalized()

    for i, ply in ipairs(participants) do
        if not IsValid(ply) then continue end
        if not ply:Alive() then ply:Spawn() end
        local t = (i-1) / math.max(1, (#participants-1))
        local pos = startPos + (endPos - startPos) * t + right * math.random(-120,120)
        ply:SetPos(pos)
        ply:SetVelocity(Vector(0,0,0))
        ply:Freeze(false)
        ply:GodDisable()
        ply:StripWeapons()
        ply:StripAmmo()
        ply.voblockparachute = false
        if weapons.GetStored("voskydiving") then
            local swep = ply:Give("voskydiving")
            if IsValid(swep) then ply:SelectWeapon("voskydiving") end
        end
        ply:SetNWBool("WZ_InDrop", true)
    end

    M.BroadcastChat("Drop in! (fallback infil)")
    timer.Simple(5, function()
        if M and M.GetState() == SLOPMATCH_WZ.STATE.INFIL then
            M.StartActive()
        end
    end)
end

-- ============================================================
-- BR gamemode overrides
-- ============================================================

function GM:PlayerSelectSpawn(ply)
    local pos = S.GetRandomGroundPos()
    -- use a nearby spawn entity if possible
    local spawns = S.GetGroundSpawns()
    if #spawns > 0 then
        return spawns[math.random(#spawns)]
    end
    -- fallback to base
    if self.BaseClass and self.BaseClass.PlayerSelectSpawn then
        return self.BaseClass.PlayerSelectSpawn(self, ply)
    end
end

function GM:PlayerSpawn(ply)
    -- Keep base model/setup behavior minimal but safe.
    player_manager.SetPlayerClass(ply, "player_default")

    ply:SetNWBool("TDM_Spectator", false)
    ply:UnSpectate()
    ply:ShouldDropWeapon(false)
    ply:SetNoDraw(false)
    ply:SetNotSolid(false)
    ply:Freeze(false)

    -- model
    local mdl = "models/player/kleiner.mdl"
    if TDM_GetModelForPlayer then
        local ok, m = pcall(TDM_GetModelForPlayer, ply)
        if ok and type(m) == "string" and m ~= "" then mdl = m end
    elseif TDM_CONFIG and TDM_CONFIG.Teams and TDM_CONFIG.Teams[1] and TDM_CONFIG.Teams[1].Models and #TDM_CONFIG.Teams[1].Models > 0 then
        mdl = TDM_CONFIG.Teams[1].Models[math.random(#TDM_CONFIG.Teams[1].Models)]
    end
    ply:SetModel(mdl)

    ply:SetHealth(100)
    ply:SetMaxHealth(100)
    ply:SetArmor(0)
    ply:SetWalkSpeed((GetConVar("tdm_player_speed") and GetConVar("tdm_player_speed"):GetInt()) or 180)
    ply:SetRunSpeed((GetConVar("tdm_sprint_speed") and GetConVar("tdm_sprint_speed"):GetInt()) or 240)

    ply:StripWeapons()
    ply:StripAmmo()

    local state = M and M.GetState() or SLOPMATCH_WZ.STATE.LOBBY
    if state == SLOPMATCH_WZ.STATE.LOBBY or state == SLOPMATCH_WZ.STATE.ENDING then
        -- lobby loadout: basic pistol/fists if available
        ply:Give("weapon_fists")
        local wep = ply:Give("weapon_pistol")
        if IsValid(wep) then ply:GiveAmmo(60, "Pistol", true) end
        ply:SelectWeapon("weapon_pistol")
    elseif state == SLOPMATCH_WZ.STATE.INFIL then
        -- infil will equip skydiving; keep empty
        ply:Give("weapon_fists")
    elseif state == SLOPMATCH_WZ.STATE.ACTIVE then
        -- mid-match spawn (gulag winner redeploy / fallback)
        ply:Give("weapon_fists")
        local pistol = ply:Give("weapon_pistol")
        if IsValid(pistol) then ply:GiveAmmo(36, "Pistol", true) end
        ply:SelectWeapon("weapon_pistol")
    end

    hook.Run("SlopmatchWZ_PlayerSpawned", ply, state)
end

function GM:PlayerInitialSpawn(ply)
    -- Call base for TDM_PlayerData setup, then adapt.
    if self.BaseClass and self.BaseClass.PlayerInitialSpawn then
        pcall(self.BaseClass.PlayerInitialSpawn, self, ply)
    end
    timer.Simple(0, function()
        if not IsValid(ply) then return end
        if ply:Team() ~= 1 and ply:Team() ~= 2 then
            ply:SetTeam(1)
        end
        ply:SetNWBool("TDM_HasTeamChoice", true)
        ply:SetNWBool("TDM_Spectator", false)
        ply:SetNWBool("WZ_Eliminated", false)

        local pd = GetPlayerData and GetPlayerData(ply)
        if pd then
            pd.awaitingLoadout = false
            pd.isSpectator = false
            pd.hasTeam = true
        end

        if M and M.GetState() == SLOPMATCH_WZ.STATE.LOBBY then
            timer.Simple(1, function()
                if IsValid(ply) and not ply:Alive() then ply:Spawn() end
            end)
        end
    end)
end

function GM:PlayerDeathThink(ply)
    local state = M and M.GetState() or SLOPMATCH_WZ.STATE.LOBBY

    if state == SLOPMATCH_WZ.STATE.LOBBY or state == SLOPMATCH_WZ.STATE.ENDING then
        if (ply.WZ_NextSpawn or 0) <= CurTime() then
            ply:Spawn()
        end
        return false
    end

    -- During infil/active: no normal respawn. Gulag/redeploy handled separately.
    if ply:GetNWBool("WZ_GulagRedeploy", false) then
        if (ply.WZ_NextSpawn or 0) <= CurTime() then
            ply:SetNWBool("WZ_GulagRedeploy", false)
            ply:Spawn()
        end
        return false
    end

    -- Spectate next alive
    S.UpdateSpectator(ply)
    return false
end

function S.UpdateSpectator(ply)
    if not IsValid(ply) then return end
    if ply:Alive() then return end
    ply:SetNWBool("TDM_Spectator", true)

    local targets = {}
    for _, p in ipairs(player.GetAll()) do
        if IsValid(p) and p:Alive() and p ~= ply and not p:GetNWBool("WZ_Eliminated", false) then
            targets[#targets + 1] = p
        end
    end
    if #targets == 0 then return end

    if not IsValid(ply:GetObserverTarget()) or ply:GetObserverTarget() == ply then
        local t = targets[math.random(#targets)]
        ply:Spectate(OBS_MODE_CHASE)
        ply:SpectateEntity(t)
    end
end

function GM:PlayerDeath(victim, inflictor, attacker)
    if not IsValid(victim) then return end
    victim.WZ_NextSpawn = CurTime() + 9999

    local state = M and M.GetState() or SLOPMATCH_WZ.STATE.LOBBY
    if state ~= SLOPMATCH_WZ.STATE.ACTIVE and state ~= SLOPMATCH_WZ.STATE.INFIL then
        victim.WZ_NextSpawn = CurTime() + 2
        return
    end

    -- Route to gulag or eliminate.
    if state == SLOPMATCH_WZ.STATE.ACTIVE and SLOPMATCH_WZ.Gulag and SLOPMATCH_WZ.Gulag.HandleDeath then
        local sent = SLOPMATCH_WZ.Gulag.HandleDeath(victim, attacker)
        if sent then return end
    end

    if M and M.MarkEliminated then
        M.MarkEliminated(victim, "killed")
    end
end

function GM:PostPlayerDeath(ply)
    local state = M and M.GetState() or SLOPMATCH_WZ.STATE.LOBBY
    if state == SLOPMATCH_WZ.STATE.ACTIVE or state == SLOPMATCH_WZ.STATE.INFIL then
        timer.Simple(0.5, function() S.UpdateSpectator(ply) end)
    end
end

function GM:CanPlayerSuicide(ply)
    local state = M and M.GetState() or SLOPMATCH_WZ.STATE.LOBBY
    if state == SLOPMATCH_WZ.STATE.ACTIVE then return true end
    return true
end

function GM:PlayerDisconnected(ply)
    -- base handles cleanup; our match hook also handles elimination.
end

-- Prevent TDM from re-spawning eliminated players via its own logic by keeping flags.
hook.Add("PlayerSpawn", "SlopmatchWZ_PostSpawnCleanup", function(ply)
    if not IsValid(ply) then return end
    if M and M.GetState() == SLOPMATCH_WZ.STATE.ACTIVE and ply:GetNWBool("WZ_Eliminated", false) then
        -- should not happen, but keep them spectator
        ply:StripWeapons()
        ply:KillSilent()
    end
end)


