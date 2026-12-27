-- ============================================================
-- (AI Slopmatch) Warzone Battle Royale
-- Shared entrypoint (runs on BOTH client and server)
-- Built off AI Slopmatch (tdm) by deriving from it.
-- ============================================================

DeriveGamemode("tdm")

GM.Name    = "(AI Slopmatch) Warzone Battle Royale"
GM.Author  = "FriendlyBacon"
GM.Email   = ""
GM.Website = ""

SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Name = GM.Name
SLOPMATCH_WZ.Version = "0.1.0-dev"
SLOPMATCH_WZ.BaseGamemode = "tdm"

include("shared/sh_wz_state.lua")
include("shared/sh_wz_config.lua")
include("shared/sh_wz_loot.lua")
