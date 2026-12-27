# (AI Slopmatch) Warzone Battle Royale (`slopmatch-wz`)

A Fortnite-feel battle royale gamemode for Garry's Mod, built off **AI Slopmatch** (`tdm`) as a separate gamemode.

## Status
WIP (Phase 1 scaffold). Core BR systems (infil, storm, loot, gulag, bot BR behavior) are being implemented.

## Required / compatible addons
- [AI Slopmatch - Fully Customizable Deathmatch Gamemode](https://steamcommunity.com/sharedfiles/filedetails/?id=3710268770) (base; this gamemode derives from `tdm`)
- [AI Slopmatch - Bots!](https://steamcommunity.com/sharedfiles/filedetails/?id=3715952791) (bot AI)
- [AI Slopmatch - QOL Improvements](https://steamcommunity.com/sharedfiles/filedetails/?id=3855761747) (QOL; compat patch for `slopmatch-wz` recognition)
- [MW/WZ Skydive/Parachute + Infil](https://steamcommunity.com/sharedfiles/filedetails/?id=2635378860) (air infil integration; fallback planned)
- ARC9 weapon base + packs (recommended; loot pulls from `TDM_CONFIG`)

## Design (v1)
- Solos (duos/trios/squads/quads + LTMs planned)
- Air infil drop (MW/WZ infil addon integration)
- Auto storm/zone with manual server overrides
- Loot from Slopmatch `TDM_CONFIG` weapon pool, with random locked attachments per weapon instance
- Gulag (map-detected/manual override)
- Bot support (BR-driven + bot-addon hooks)

## Dev
Structured for gmpublisher / GMA packaging (addon root contains `gamemodes/`).

## License
TBD
