-- Client BR helpers: suppress base TDM menu auto-open in WZ
SLOPMATCH_WZ = SLOPMATCH_WZ or {}

-- Suppress base TDM menus that conflict with BR flow (v1)
timer.Simple(1, function()
    if engine.ActiveGamemode() ~= "slopmatch-wz" then return end
    net.Receive("TDM_OpenMainMenu", function() end)
    net.Receive("TDM_OpenTeamSelect", function() end)
    net.Receive("TDM_OpenLoadoutMenu", function() end)
end)

hook.Add("InitPostEntity", "SlopmatchWZ_ClientInit", function()
    if engine.ActiveGamemode() ~= "slopmatch-wz" then return end
    timer.Simple(2, function()
        -- close any lingering TDM menus
        for _, v in ipairs(vgui.GetWorldPanel():GetChildren()) do
            if IsValid(v) and v:GetName() == "DFrame" then
                local t = (v.GetTitle and v:GetTitle()) or ""
                -- don't aggressively close everything; just leave it
            end
        end
    end)
end)
