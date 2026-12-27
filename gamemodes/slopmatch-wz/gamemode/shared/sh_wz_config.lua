-- Shared config / convars for Slopmatch WZ
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Cfg = SLOPMATCH_WZ.Cfg or {}

local function S(name, default, help, flags)
    flags = flags or bit.bor(FCVAR_ARCHIVE, FCVAR_NOTIFY, FCVAR_REPLICATED)
    if not ConVarExists(name) then
        CreateConVar(name, tostring(default), flags, help or "")
    end
    return GetConVar(name)
end

-- Match / lobby
S("slopmatch_wz_min_players", 2, "Minimum players/bots to start a match")
S("slopmatch_wz_countdown", 15, "Lobby countdown seconds")
S("slopmatch_wz_bot_fill", 0, "Auto-fill bots automatically (0 = let QOL/bot panel decide)")
S("slopmatch_wz_bot_count", 18, "Target total players in BR (bots fill remaining slots)")
S("slopmatch_wz_team_size", 1, "Team size (1=solos). Future: 2/3/4")
S("slopmatch_wz_mode", "solo", "Mode id (solo). Future: duos/trios/squads/quads/ltm")

-- Zone / storm
S("slopmatch_wz_zone_auto", 1, "Auto-calculate storm zone from map (1/0)")
S("slopmatch_wz_zone_damage", 2, "Base out-of-zone damage per tick")
S("slopmatch_wz_zone_tick", 1.0, "Out-of-zone damage tick interval seconds")
S("slopmatch_wz_zone_phases", 6, "Number of storm phases")
S("slopmatch_wz_zone_hold", 25, "Seconds between shrinks (base)")
S("slopmatch_wz_zone_shrink", 45, "Shrink duration seconds (base)")
S("slopmatch_wz_zone_center_x", 0, "Manual zone center X (0 = auto)")
S("slopmatch_wz_zone_center_y", 0, "Manual zone center Y (0 = auto)")
S("slopmatch_wz_zone_radius", 0, "Manual starting zone radius (0 = auto)")

-- Loot
S("slopmatch_wz_loot_enabled", 1, "Enable BR ground loot spawning")
S("slopmatch_wz_loot_density", 1.0, "Loot density multiplier")
S("slopmatch_wz_loot_attachments_random", 1, "Randomize attachments per weapon instance")
S("slopmatch_wz_loot_attachments_locked", 1, "Lock attachments on looted weapons")

-- Gulag
S("slopmatch_wz_gulag", 1, "Enable gulag (solos)")
S("slopmatch_wz_gulag_timeout", 60, "Gulag fight timeout seconds")
S("slopmatch_wz_gulag_ax", 0, "Manual gulag spawn A X (0=auto)")
S("slopmatch_wz_gulag_ay", 0, "Manual gulag spawn A Y")
S("slopmatch_wz_gulag_az", 0, "Manual gulag spawn A Z")
S("slopmatch_wz_gulag_bx", 0, "Manual gulag spawn B X (0=auto)")
S("slopmatch_wz_gulag_by", 0, "Manual gulag spawn B Y")
S("slopmatch_wz_gulag_bz", 0, "Manual gulag spawn B Z")

-- Infil
S("slopmatch_wz_infil_enabled", 1, "Use air infil when available")
S("slopmatch_wz_infil_fallback", 1, "Allow fallback spawn when infil addon/path missing")
S("slopmatch_wz_infil_cinematic", 0, "Use cinematic infil addon plane flow (experimental, 4-player oriented)")

-- Attachment unlock-on-duplicate pickup
S("slopmatch_wz_att_unlock_enabled", 1, "Unlock ARC9 attachments when picking up a duplicate weapon class")
S("slopmatch_wz_att_unlock_count", 1, "How many attachments to unlock per duplicate pickup (1-10)")
S("slopmatch_wz_att_unlock_batch_max", 1, "Max random batch size (used when count=0 for random batch mode)")
S("slopmatch_wz_att_unlock_cosmetics", 0, "Allow cosmetic attachments (camos/charms/stickers) to be unlocked")
S("slopmatch_wz_att_unlock_notify", 1, "Notify player when attachments unlock")

-- Debug
S("slopmatch_wz_debug", 0, "Debug logging")

function SLOPMATCH_WZ.Cfg.GetInt(name, fallback)
    local c = GetConVar(name)
    return c and c:GetInt() or (fallback or 0)
end

function SLOPMATCH_WZ.Cfg.GetFloat(name, fallback)
    local c = GetConVar(name)
    return c and c:GetFloat() or (fallback or 0)
end

function SLOPMATCH_WZ.Cfg.GetBool(name, fallback)
    local c = GetConVar(name)
    if not c then return fallback end
    return c:GetBool()
end

function SLOPMATCH_WZ.Cfg.GetString(name, fallback)
    local c = GetConVar(name)
    return c and c:GetString() or (fallback or "")
end



