-- ============================================================
-- Gulag system (Phase 4)
-- Auto-detect arena from map markers/navmesh; manual override via convars.
-- Solo v1: first death -> gulag 1v1, winner redeploys, loser eliminated.
-- ============================================================
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Gulag = SLOPMATCH_WZ.Gulag or {}

local G = SLOPMATCH_WZ.Gulag

G.Queue = G.Queue or {}
G.Active = false
G.FighterA = nil
G.FighterB = nil
G.Arena = nil

local function dprint(msg)
    if SLOPMATCH_WZ.Cfg and SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_debug", false) then
        print("[Slopmatch WZ][Gulag] " .. tostring(msg))
    end
end

local function sid(ply)
    if not IsValid(ply) then return nil end
    if ply:IsBot() then return "BOT_" .. ply:EntIndex() end
    return ply:SteamID64()
end

function G.Reset()
    G.Queue = {}
    G.Active = false
    G.FighterA = nil
    G.FighterB = nil
    for _, ply in ipairs(player.GetAll()) do
        if IsValid(ply) then
            ply:SetNWBool("WZ_InGulag", false)
        end
    end
end

local function isArenaMarker(ent)
    if not IsValid(ent) then return false end
    local c = string.lower(ent:GetClass() or "")
    local n = string.lower(ent:GetName() or "")
    if c:find("gulag") or n:find("gulag") then return true end
    if c == "info_target" and (n:find("wz_gulag") or n:find("gulag")) then return true end
    return false
end

function G.DetectArena()
    if G.Arena and G.Arena.a and G.Arena.b then return G.Arena end

    -- Manual override
    local ax = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_ax", 0)
    local ay = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_ay", 0)
    local az = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_az", 0)
    local bx = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_bx", 0)
    local by = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_by", 0)
    local bz = SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_bz", 0)
    if ax ~= 0 or ay ~= 0 then
        G.Arena = { a = Vector(ax,ay,az), b = Vector(bx,by,bz), center = Vector((ax+bx)/2,(ay+by)/2,(az+bz)/2) }
        return G.Arena
    end

    -- Map markers
    local markers = {}
    for _, ent in ipairs(ents.GetAll()) do
        if isArenaMarker(ent) then markers[#markers+1] = ent:GetPos() end
    end
    if #markers >= 2 then
        table.sort(markers, function(p,q) return p.x < q.x end)
        G.Arena = { a = markers[1] + Vector(0,0,8), b = markers[#markers] + Vector(0,0,8), center = (markers[1]+markers[#markers])/2 }
        dprint("Arena from map markers")
        return G.Arena
    end
    if #markers == 1 then
        local c = markers[1]
        G.Arena = { a = c + Vector(-200,0,8), b = c + Vector(200,0,8), center = c }
        dprint("Arena from single marker")
        return G.Arena
    end

    -- Auto: pick a spot far from zone center (or spawn center) using navmesh or spawns
    local center = (SLOPMATCH_WZ.GetZone and SLOPMATCH_WZ.GetZone().center) or Vector(0,0,0)
    local bestA, bestB
    if navmesh and navmesh.IsLoaded and navmesh.IsLoaded() then
        local areas = navmesh.GetAllNavAreas() or {}
        local candidates = {}
        for _, a in ipairs(areas) do
            if IsValid(a) and a:GetSizeX() > 100 and a:GetSizeY() > 100 then
                local p = a:GetCenter()
                local dist = p:Distance(center)
                candidates[#candidates+1] = {pos=p, dist=dist}
            end
        end
        table.sort(candidates, function(x,y) return x.dist > y.dist end)
        if #candidates >= 2 then
            bestA = candidates[1].pos + Vector(0,0,16)
            -- find a nearby second point
            local base = candidates[1].pos
            local pick = candidates[2].pos
            for i=2, math.min(#candidates, 30) do
                local p = candidates[i].pos
                local d = p:Distance(base)
                if d > 300 and d < 1500 then pick = p break end
            end
            bestB = pick + Vector(0,0,16)
        end
    end

    if not bestA then
        -- fallback: offset from center
        bestA = center + Vector(3000, 3000, 200)
        bestB = center + Vector(3400, 3000, 200)
        local tra = util.TraceLine({start=bestA+Vector(0,0,2000), endpos=bestA-Vector(0,0,10000), mask=MASK_SOLID_BRUSHONLY})
        local trb = util.TraceLine({start=bestB+Vector(0,0,2000), endpos=bestB-Vector(0,0,10000), mask=MASK_SOLID_BRUSHONLY})
        if tra.Hit then bestA = tra.HitPos + Vector(0,0,16) end
        if trb.Hit then bestB = trb.HitPos + Vector(0,0,16) end
    end

    G.Arena = { a = bestA, b = bestB, center = (bestA + bestB) / 2 }
    dprint("Arena auto-detected: " .. tostring(bestA) .. " / " .. tostring(bestB))
    return G.Arena
end

function G.HasUsedGulag(ply)
    return IsValid(ply) and ply:GetNWBool("WZ_GulagUsed", false)
end

function G.HandleDeath(victim, attacker)
    if not SLOPMATCH_WZ.Cfg.GetBool("slopmatch_wz_gulag", true) then return false end
    if not IsValid(victim) then return false end
    if G.HasUsedGulag(victim) then return false end
    if SLOPMATCH_WZ.Match and SLOPMATCH_WZ.Match.GetState() ~= SLOPMATCH_WZ.STATE.ACTIVE then return false end

    -- Only send to gulag while match is active and there are enough players
    local arena = G.DetectArena()
    if not arena then return false end

    victim:SetNWBool("WZ_GulagUsed", true)
    victim:SetNWBool("WZ_InGulag", true)
    victim.WZ_NextSpawn = CurTime() + 9999

    G.Queue[#G.Queue+1] = victim
    dprint("Queued " .. victim:Nick() .. " for gulag (" .. #G.Queue .. " in queue)")

    timer.Simple(0.2, function()
        G.TryStartFight()
    end)
    return true
end

local function cleanseQueue()
    local out = {}
    for _, ply in ipairs(G.Queue) do
        if IsValid(ply) and ply:GetNWBool("WZ_InGulag", false) and not ply:Alive() then
            out[#out+1] = ply
        end
    end
    G.Queue = out
end

function G.TryStartFight()
    if G.Active then return end
    cleanseQueue()
    if #G.Queue < 2 then
        -- if only 1 in queue and match is ending soon, keep waiting
        return
    end

    local a = table.remove(G.Queue, 1)
    local b = table.remove(G.Queue, 1)
    if not IsValid(a) or not IsValid(b) then
        if IsValid(a) then table.insert(G.Queue, 1, a) end
        if IsValid(b) then table.insert(G.Queue, 1, b) end
        cleanseQueue()
        return
    end

    G.Active = true
    G.FighterA = a
    G.FighterB = b

    local arena = G.DetectArena()
    G.SpawnFighter(a, arena.a, arena.b)
    G.SpawnFighter(b, arena.b, arena.a)

    a:ChatPrint("[WZ] Gulag! Win to redeploy.")
    b:ChatPrint("[WZ] Gulag! Win to redeploy.")
    dprint("Gulag fight: " .. a:Nick() .. " vs " .. b:Nick())

    timer.Create("SlopmatchWZ_GulagTimeout", SLOPMATCH_WZ.Cfg.GetFloat("slopmatch_wz_gulag_timeout", 60), 1, function()
        if not G.Active then return end
        -- decide by health
        local ha = IsValid(a) and a:Alive() and a:Health() or 0
        local hb = IsValid(b) and b:Alive() and b:Health() or 0
        if ha == hb then
            -- random
            if math.random(2) == 1 then G.FinishFight(a, b, "timeout") else G.FinishFight(b, a, "timeout") end
        elseif ha > hb then
            G.FinishFight(a, b, "timeout")
        else
            G.FinishFight(b, a, "timeout")
        end
    end)
end

function G.SpawnFighter(ply, pos, lookAt)
    if not IsValid(ply) then return end
    ply:SetNWBool("WZ_InGulag", true)
    ply:SetNWBool("WZ_Eliminated", false)
    ply:Spawn()
    ply:SetPos(pos)
    ply:SetEyeAngles((lookAt - pos):Angle())
    ply:Freeze(true)
    ply:StripWeapons()
    ply:StripAmmo()
    ply:SetHealth(100)
    ply:SetMaxHealth(100)
    ply:SetArmor(100)

    -- Gulag loadout: pistol or random TDM secondary
    local gave = false
    local pool = (TDM_CONFIG and TDM_CONFIG.Weapons) or {}
    local pistols = {}
    for _, def in ipairs(pool) do
        if type(def) == "table" and (def.slot == "secondary" or def.weaponCategory == "pi" or def.category == "pi") and type(def.class) == "string" then
            pistols[#pistols+1] = def.class
        end
    end
    if #pistols > 0 then
        local cls = pistols[math.random(#pistols)]
        local wep = ply:Give(cls)
        if IsValid(wep) then
            gave = true
            ply:GiveAmmo(120, wep:GetPrimaryAmmoType(), true)
            ply:SelectWeapon(cls)
        end
    end
    if not gave then
        local p = ply:Give("weapon_pistol")
        if IsValid(p) then ply:GiveAmmo(60, "Pistol", true) ply:SelectWeapon("weapon_pistol") end
    end
    ply:Give("weapon_fists")

    timer.Simple(3, function()
        if IsValid(ply) then ply:Freeze(false) end
    end)
end

function G.RedeployWinner(ply)
    if not IsValid(ply) then return end
    ply:SetNWBool("WZ_InGulag", false)
    ply:SetNWBool("WZ_Eliminated", false)
    ply:SetNWBool("WZ_GulagRedeploy", true)
    ply.WZ_NextSpawn = CurTime() + 2

    -- Mark alive again
    local id = sid(ply)
    if id and SLOPMATCH_WZ.Match then
        SLOPMATCH_WZ.Match.Alive[id] = true
        SLOPMATCH_WZ.Match.Eliminated[id] = nil
    end

    timer.Simple(2.5, function()
        if not IsValid(ply) then return end
        if not ply:Alive() then ply:Spawn() end
        -- redeploy above center
        local zone = SLOPMATCH_WZ.GetZone and SLOPMATCH_WZ.GetZone() or nil
        local center = (zone and zone.center) or Vector(0,0,0)
        local tr = util.TraceLine({start=center + Vector(0,0,8000), endpos=center - Vector(0,0,10000), mask=MASK_SOLID_BRUSHONLY})
        local base = tr.Hit and tr.HitPos or center
        ply:SetPos(base + Vector(math.random(-300,300), math.random(-300,300), 2500))
        ply:SetVelocity(Vector(0,0,0))
        if weapons.GetStored("voskydiving") then
            local swep = ply:Give("voskydiving")
            if IsValid(swep) then ply:SelectWeapon("voskydiving") end
        end
        ply:ChatPrint("[WZ] Gulag won! Redeploying...")
    end)
end

function G.EliminateLoser(ply)
    if not IsValid(ply) then return end
    ply:SetNWBool("WZ_InGulag", false)
    ply:SetNWBool("WZ_Eliminated", true)
    ply.WZ_NextSpawn = CurTime() + 9999
    ply:StripWeapons()
    if ply:Alive() then ply:KillSilent() end
    if SLOPMATCH_WZ.Match and SLOPMATCH_WZ.Match.MarkEliminated then
        -- mark eliminated if not already
        local id = sid(ply)
        if id and not SLOPMATCH_WZ.Match.Eliminated[id] then
            SLOPMATCH_WZ.Match.MarkEliminated(ply, "gulag")
        end
    end
end

function G.FinishFight(winner, loser, reason)
    if not G.Active then return end
    G.Active = false
    timer.Remove("SlopmatchWZ_GulagTimeout")

    G.FighterA = nil
    G.FighterB = nil

    if IsValid(loser) then
        loser:ChatPrint("[WZ] Gulag lost.")
        G.EliminateLoser(loser)
    end
    if IsValid(winner) then
        G.RedeployWinner(winner)
    end

    dprint("Gulag finished (" .. tostring(reason) .. ") winner=" .. (IsValid(winner) and winner:Nick() or "nil"))

    timer.Simple(1, function() G.TryStartFight() end)
end

hook.Add("PlayerDeath", "SlopmatchWZ_GulagDeath", function(victim, inflictor, attacker)
    if not G.Active then return end
    if victim ~= G.FighterA and victim ~= G.FighterB then return end

    local winner = (victim == G.FighterA) and G.FighterB or G.FighterA
    local loser = victim
    timer.Simple(0.1, function()
        G.FinishFight(winner, loser, "kill")
    end)
end)

hook.Add("PlayerDisconnected", "SlopmatchWZ_GulagDisconnect", function(ply)
    if not G.Active then return end
    if ply ~= G.FighterA and ply ~= G.FighterB then return end
    local winner = (ply == G.FighterA) and G.FighterB or G.FighterA
    local loser = ply
    G.FinishFight(winner, loser, "disconnect")
end)

hook.Add("SlopmatchWZ_StateChanged", "SlopmatchWZ_GulagState", function(state)
    if state == SLOPMATCH_WZ.STATE.LOBBY or state == SLOPMATCH_WZ.STATE.ENDING then
        G.Reset()
        timer.Remove("SlopmatchWZ_GulagTimeout")
    end
end)
