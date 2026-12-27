SLOPMATCH_WZ = SLOPMATCH_WZ or {}

hook.Add("PostDrawTranslucentRenderables", "SlopmatchWZ_DrawZone", function()
    local ok, err = pcall(function()
        local radius = GetGlobalFloat("WZ_ZoneRadius", 0)
        if not radius or radius <= 0 or radius > 100000 then return end
        local center = GetGlobalVector("WZ_ZoneCenter", Vector(0,0,0))
        if not center or center == Vector(0,0,0) then return end

        local lp = LocalPlayer()
        if not IsValid(lp) then return end

        local z = lp:GetPos().z
        local segs = 64
        local col = Color(120, 180, 255, 120)

        for _, h in ipairs({0, 64}) do
            local zz = z - 32 + h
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
    end)
    if not ok then
        hook.Remove("PostDrawTranslucentRenderables", "SlopmatchWZ_DrawZone")
        print("[Slopmatch WZ] Zone render disabled: " .. tostring(err))
    end
end)
