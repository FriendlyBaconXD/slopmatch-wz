-- Client BR helpers: suppress base TDM/QOL menu auto-open in WZ
SLOPMATCH_WZ = SLOPMATCH_WZ or {}

local function absorbNet(name)
    if not net or not net.Receive then return end
    pcall(function()
        net.Receive(name, function(len)
            -- Drain payload to avoid unread-net warnings/desync.
            local bytes = math.floor((tonumber(len) or 0) / 8)
            if bytes > 0 and net.ReadData then
                pcall(net.ReadData, bytes)
            end
        end)
    end)
end

local function suppressMenus()
    if engine.ActiveGamemode() ~= "slopmatch-wz" then return end
    -- Base TDM menus
    absorbNet("TDM_OpenMainMenu")
    absorbNet("TDM_OpenTeamSelect")
    absorbNet("TDM_OpenLoadoutMenu")
    absorbNet("TDM_OpenClassMenu")
    -- QOL/ARC9 autodetect prompts (if any version sends them)
    absorbNet("TDMARC9_Prompt")
    absorbNet("TDMARC9_BotsPrompt")
end

timer.Simple(0, suppressMenus)
timer.Simple(1, suppressMenus)
timer.Simple(3, suppressMenus)

hook.Add("InitPostEntity", "SlopmatchWZ_ClientInit", function()
    if engine.ActiveGamemode() ~= "slopmatch-wz" then return end
    suppressMenus()
    timer.Simple(2, suppressMenus)
end)
