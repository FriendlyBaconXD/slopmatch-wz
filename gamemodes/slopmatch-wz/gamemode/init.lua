-- ============================================================
-- (AI Slopmatch) Warzone Battle Royale - Server entrypoint
-- ============================================================

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")
AddCSLuaFile("shared/sh_wz_state.lua")
AddCSLuaFile("shared/sh_wz_config.lua")
AddCSLuaFile("shared/sh_wz_loot.lua")
AddCSLuaFile("client/cl_wz_hud.lua")
AddCSLuaFile("client/cl_wz_zone.lua")
AddCSLuaFile("client/cl_wz_infil.lua")

include("shared.lua")

include("server/sv_wz_compat.lua")
include("server/sv_wz_zone.lua")
include("server/sv_wz_loot.lua")
include("server/sv_wz_gulag.lua")
include("server/sv_wz_spawn.lua")
include("server/sv_wz_bots.lua")
include("server/sv_wz_attachment_unlocks.lua")
include("server/sv_wz_match.lua")

print("[Slopmatch WZ] Server loaded (base: " .. tostring(SLOPMATCH_WZ.BaseGamemode) .. ")")

