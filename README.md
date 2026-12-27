# (AI Slopmatch) Warzone Battle Royale (`slopmatch-wz`)

A Fortnite-feel battle royale gamemode for Garry's Mod, built off **AI Slopmatch** (`tdm`) as a separate gamemode.

## Status
Phases 0-6 implemented (v1 ready framework).

- Phase 0: inspected base `tdm`, bots addon, QOL addon, and infil addon (2635378860) APIs.
- Phase 1: gamemode scaffold (`slopmatch-wz`) derived from `tdm`, gmpublisher structure, QOL compat patch.
- Phase 2: BR match loop (lobby -> infil -> active -> ending), solo elimination/no-respawn, spectator routing, bot fill (`tdmbot`), TDM round-state compatibility.
- Phase 3: auto storm/zone (map-based) with manual overrides, ground loot from `TDM_CONFIG.Weapons`, random locked ARC9 attachments per weapon instance, basic BR HUD/zone visuals.
- Phase 4: Gulag (map-detected/auto/manual arena), queue + 1v1, winner redeploy, loser elimination.
- Phase 5: Bot BR driving (zone-seek/loot-seek nudges via `TDMBots` goals) + exposed hooks/helpers for bot addons.
- Phase 6: Packaging/readiness polish (addon.json/gmpublisher layout, README/convars/commands, static Lua structural check).

## Required / compatible addons
- [AI Slopmatch - Fully Customizable Deathmatch Gamemode](https://steamcommunity.com/sharedfiles/filedetails/?id=3710268770) (base; derives from `tdm`)
- [AI Slopmatch - Bots!](https://steamcommunity.com/sharedfiles/filedetails/?id=3715952791) (bot AI)
- [AI Slopmatch - QOL Improvements](https://steamcommunity.com/sharedfiles/filedetails/?id=3855761747) (QOL; compat patch for `slopmatch-wz` recognition)
- [MW/WZ Skydive/Parachute + Infil](https://steamcommunity.com/sharedfiles/filedetails/?id=2635378860) (air infil/skydive SWEP integration; fallback drop supported)
- [Random Weapon Chests (Loot Boxes)](https://steamcommunity.com/sharedfiles/filedetails/?id=3527899753) (optional loot chest system; WZ can use `slopmatch_wz_loot_system rwc`)
- ARC9 weapon base + packs (recommended; loot pulls from `TDM_CONFIG`)

## Design (v1)
- Solos (duos/trios/squads/quads + LTMs planned)
- Air infil drop (uses infil addon skydiving SWEPs when available; fallback drop supported)
- Auto storm/zone with manual server overrides
- Loot from Slopmatch `TDM_CONFIG` weapon pool, with random locked attachments per weapon instance
- Duplicate ARC9 pickup unlocks: walking over a same-class ARC9 ground weapon unlocks random compatible attachment(s) for that owned weapon (configurable)
- Gulag (map-detected/manual override)
- Bot support (BR-driven zone/loot nudging + TDM-bot compatibility via round/config semantics)

## Console commands (admin)
- `slopmatch_wz_start` - force start infil/match
- `slopmatch_wz_lobby` - return to lobby
- `slopmatch_wz_end` - end current match

## Key convars
- `slopmatch_wz_min_players`, `slopmatch_wz_countdown`, `slopmatch_wz_bot_fill`
- `slopmatch_wz_zone_auto`, `slopmatch_wz_zone_center_x/y`, `slopmatch_wz_zone_radius`, `slopmatch_wz_zone_phases`
- `slopmatch_wz_loot_enabled`, `slopmatch_wz_loot_density`, `slopmatch_wz_loot_attachments_random/locked`
- `slopmatch_wz_gulag`, `slopmatch_wz_gulag_timeout`, `slopmatch_wz_gulag_ax/ay/az/bx/by/bz`
- `slopmatch_wz_infil_enabled`, `slopmatch_wz_infil_fallback`, `slopmatch_wz_infil_cinematic`
- `slopmatch_wz_att_unlock_enabled`, `slopmatch_wz_att_unlock_count`, `slopmatch_wz_att_unlock_batch_max`, `slopmatch_wz_att_unlock_cosmetics`, `slopmatch_wz_att_unlock_notify`

## Dev
Structured for gmpublisher / GMA packaging (addon root contains `gamemodes/`).

## License
TBD


