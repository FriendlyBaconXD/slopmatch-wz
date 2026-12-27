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

-- Neutralize base TDM round engine so it doesn't fight BR flow.
function SLOPMATCH_WZ.Compat.NeutralizeBaseTDM()
    -- Stop base timers
    for _, t in ipairs({
        "TDM_RoundTimer",
        "TDM_WarmupTimer",
        "TDM_CheckPlayers",
        "TDM_AmbientMusic",
        "TDM_AmbientMusicInitial",
        "TDM_RestartTransition",
        "TDM_GunfightThink",
        "GAME_START_DELAY",
    }) do
        timer.Remove(t)
    end

    -- Mark round inactive/waiting in TDM terms (bots see this as not playable until we sync active)
    if TDM_Round then
        TDM_Round.active = false
        TDM_Round.warmup = false
        TDM_Round.waiting = true
    end

    -- Prevent base functions from restarting rounds
    if type(TDM_StartWarmup) == "function" then
        _G._WZ_OldTDMStartWarmup = _G._WZ_OldTDMStartWarmup or TDM_StartWarmup
        TDM_StartWarmup = function()
            if SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then
                SLOPMATCH_WZ.Compat.SyncRoundState()
                return
            end
            return _G._WZ_OldTDMStartWarmup()
        end
    end
    if type(TDM_StartRound) == "function" then
        _G._WZ_OldTDMStartRound = _G._WZ_OldTDMStartRound or TDM_StartRound
        TDM_StartRound = function()
            if SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then
                SLOPMATCH_WZ.Compat.SyncRoundState()
                return
            end
            return _G._WZ_OldTDMStartRound()
        end
    end
    if type(TDM_CheckPlayerCount) == "function" then
        _G._WZ_OldTDMCheckPlayerCount = _G._WZ_OldTDMCheckPlayerCount or TDM_CheckPlayerCount
        TDM_CheckPlayerCount = function()
            if SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then return end
            return _G._WZ_OldTDMCheckPlayerCount()
        end
    end

    hook.Remove("PostCleanupMap", "TDM_PostCleanup")
end

hook.Add("Initialize", "SlopmatchWZ_CompatInit", function()
    timer.Simple(0, function()
        SLOPMATCH_WZ.Compat.NeutralizeBaseTDM()
        SLOPMATCH_WZ.Compat.ApplyBRSoloMode()
        SLOPMATCH_WZ.Compat.ImportWorkshopMaps()
        SLOPMATCH_WZ.Compat.SyncRoundState()
        SLOPMATCH_WZ.Compat.Log("Compat initialized")
    end)
end)

hook.Add("InitPostEntity", "SlopmatchWZ_CompatPostInit", function()
    timer.Simple(1, function()
        SLOPMATCH_WZ.Compat.NeutralizeBaseTDM()
    end)
    timer.Simple(3, function()
        SLOPMATCH_WZ.Compat.NeutralizeBaseTDM()
    end)
end)


function SLOPMATCH_WZ.Compat.ImportWorkshopMaps()
    if not TDM_CONFIG then return {} end
    TDM_CONFIG.MapPool = TDM_CONFIG.MapPool or {}

    local existing = {}
    for _, m in ipairs(TDM_CONFIG.MapPool) do
        if type(m) == "string" then existing[m:lower()] = true end
    end

    local found = file.Find("maps/*.bsp", "GAME") or {}
    local added = {}
    for _, f in ipairs(found) do
        local map = string.StripExtension(f):lower()
        -- skip engine/test/maps that are usually not playable BR targets? keep broad, but skip obvious prefixes
        if map ~= "" and not existing[map] then
            local skip = map:match("^background") or map:match("^devtest") or map:match("^ep1_") or map:match("^ep2_") or map:match("^c%d") or map == "credits"
            if not skip then
                table.insert(TDM_CONFIG.MapPool, map)
                existing[map] = true
                table.insert(added, map)
            end
        end
    end

    table.sort(TDM_CONFIG.MapPool)
    print("[Slopmatch WZ] Map pool size: " .. #TDM_CONFIG.MapPool .. " (added " .. #added .. " mounted maps)")
    return added
end

concommand.Add("slopmatch_wz_import_maps", function(ply)
    if IsValid(ply) and not ply:IsAdmin() then return end
    local added = SLOPMATCH_WZ.Compat.ImportWorkshopMaps()
    local msg = "[Slopmatch WZ] Imported " .. tostring(#added) .. " maps into pool."
    print(msg)
    if IsValid(ply) then ply:ChatPrint(msg) end
end)
function SLOPMATCH_WZ.Compat.ApplyBRSoloMode()
    -- Solo BR behaves as FFA for bot targeting and base logic.
    if TDM_CONFIG then
        TDM_CONFIG.GamemodeType = 1 -- FFA
    end
    RunConsoleCommand("tdm_bots_teammode", "auto")
end

-- Keep neutralizing if base tries again
timer.Create("SlopmatchWZ_KeepNeutralized", 5, 0, function()
    if not SLOPMATCH_WZ.Compat.IsSlopmatchWZ() then return end
    timer.Remove("TDM_RoundTimer")
    timer.Remove("TDM_WarmupTimer")
    timer.Remove("TDM_CheckPlayers")
    if TDM_Round then
        -- only enforce when we own the state
        SLOPMATCH_WZ.Compat.SyncRoundState()
    end
    if TDM_CONFIG and TDM_CONFIG.GamemodeType ~= 1 then
        TDM_CONFIG.GamemodeType = 1
    end
end)


