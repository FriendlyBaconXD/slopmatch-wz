SLOPMATCH_WZ = SLOPMATCH_WZ or {}

hook.Add("PostDrawTranslucentRenderables", "SlopmatchWZ_DrawZone", function()
    local radius = GetGlobalFloat("WZ_ZoneRadius", 0)
    if radius <= 0 then return end
    local center = GetGlobalVector("WZ_ZoneCenter", Vector(0,0,0))
    if center == Vector(0,0,0) then return end

    local lp = LocalPlayer()
    if not IsValid(lp) then return end

    local z = lp:GetPos().z
    local segs = 96
    local col = Color(120, 180, 255, 120)
    local col2 = Color(255, 255, 255, 30)

    -- simple ring (few stacked heights for visibility)
    for _, h in ipairs({0, 64, 128}) do
        local zz = z - 64 + h
        local prev
        for i = 0, segs do
            local a = (i / segs) * math.pi * 2
            local p = Vector(center.x + math.cos(a) * radius, center.y + math.sin(a) * radius, zz)
            if prev then
                render.DrawLine(prev, p, col, true)
            end
            prev = p
        end
    end

    -- center marker
    render.DrawLine(center + Vector(0,0,z-200), center + Vector(0,0,z+800), Color(120,200,255,80), true)
end)
