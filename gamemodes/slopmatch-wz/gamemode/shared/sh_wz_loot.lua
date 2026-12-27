-- Shared loot definitions / helpers (built from TDM_CONFIG)
SLOPMATCH_WZ = SLOPMATCH_WZ or {}
SLOPMATCH_WZ.Loot = SLOPMATCH_WZ.Loot or {}

-- Rarity weights (FN-ish feel; tunable)
SLOPMATCH_WZ.Loot.RarityWeights = {
    common    = 50,
    uncommon  = 30,
    rare      = 15,
    epic      = 4,
    legendary = 1,
}

SLOPMATCH_WZ.Loot.RarityOrder = { "common", "uncommon", "rare", "epic", "legendary" }

function SLOPMATCH_WZ.Loot.GetPool()
    -- Built at runtime from TDM_CONFIG.Weapons on server; clients may receive a subset.
    return SLOPMATCH_WZ.Loot._pool or {}
end

function SLOPMATCH_WZ.Loot.GetWeaponDef(className)
    if TDM_GetWeaponDef then return TDM_GetWeaponDef(className) end
    for _, def in ipairs((TDM_CONFIG and TDM_CONFIG.Weapons) or {}) do
        if def.class == className then return def end
    end
    return nil
end
