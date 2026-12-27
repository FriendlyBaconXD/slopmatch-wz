SLOPMATCH_WZ = SLOPMATCH_WZ or {}

surface.CreateFont("WZ_HUD_Large", { font = "Arial", size = 36, weight = 800, antialias = true })
surface.CreateFont("WZ_HUD_Med", { font = "Arial", size = 24, weight = 700, antialias = true })
surface.CreateFont("WZ_HUD_Small", { font = "Arial", size = 18, weight = 600, antialias = true })

local function stateName(s)
    local t = SLOPMATCH_WZ.StateNames or {}
    return t[s] or "?"
end

hook.Add("HUDPaint", "SlopmatchWZ_HUD", function()
    local ok, err = pcall(function()
        local ply = LocalPlayer()
        if not IsValid(ply) then return end

        local s = GetGlobalInt("WZ_State", 0)
        local alive = GetGlobalInt("WZ_Alive", 0)
        local countdown = GetGlobalInt("WZ_Countdown", 0)
        local winner = GetGlobalString("WZ_Winner", "")
        local phase = GetGlobalInt("WZ_ZonePhase", 0)

        local x, y = ScrW() - 24, 24
        draw.SimpleTextOutlined("(AI Slopmatch) Warzone Battle Royale", "WZ_HUD_Med", x, y, Color(255,255,255), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0,0,0,200))
        y = y + 30
        draw.SimpleTextOutlined("State: " .. stateName(s), "WZ_HUD_Small", x, y, Color(220,220,220), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0,0,0,200))
        y = y + 22
        draw.SimpleTextOutlined("Alive: " .. tostring(alive), "WZ_HUD_Large", x, y, Color(255,220,80), TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP, 1, Color(0,0,0,220))

        if s == 0 then
            draw.SimpleTextOutlined("Match starts in: " .. tostring(math.max(0,countdown)) .. "s", "WZ_HUD_Med", ScrW()/2, ScrH()*0.18, Color(255,255,255), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0,0,0,220))
            draw.SimpleTextOutlined("Admin: slopmatch_wz_start", "WZ_HUD_Small", ScrW()/2, ScrH()*0.18 + 28, Color(200,200,200), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0,0,0,200))
        end

        if s == 4 and winner ~= "" then
            draw.SimpleTextOutlined("WINNER: " .. winner, "WZ_HUD_Large", ScrW()/2, ScrH()*0.25, Color(120,255,120), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 2, Color(0,0,0,220))
        end

        if ply:GetNWBool("WZ_InGulag", false) then
            draw.SimpleTextOutlined("GULAG - WIN TO REDEPLOY", "WZ_HUD_Large", ScrW()/2, ScrH()*0.2, Color(255,120,120), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 2, Color(0,0,0,220))
        end

        if ply:GetNWBool("WZ_Eliminated", false) and not ply:GetNWBool("WZ_InGulag", false) then
            draw.SimpleTextOutlined("ELIMINATED - SPECTATING", "WZ_HUD_Med", ScrW()/2, ScrH()*0.82, Color(255,180,180), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0,0,0,220))
        end

        local zoneR = GetGlobalFloat("WZ_ZoneRadius", 0)
        local shrinkEnd = GetGlobalFloat("WZ_ZoneShrinkEnd", 0)
        local nextPhase = GetGlobalFloat("WZ_ZoneNextPhase", 0)
        if zoneR > 0 and (s == 2 or s == 1) then
            local msg = "Storm Phase: " .. tostring(phase) .. " | Radius: " .. tostring(math.floor(zoneR))
            if shrinkEnd > CurTime() then
                msg = msg .. " | Shrinking: " .. tostring(math.ceil(shrinkEnd - CurTime())) .. "s"
            elseif nextPhase > CurTime() then
                msg = msg .. " | Next: " .. tostring(math.ceil(nextPhase - CurTime())) .. "s"
            end
            draw.SimpleTextOutlined(msg, "WZ_HUD_Small", ScrW()/2, ScrH()-40, Color(120,200,255), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM, 1, Color(0,0,0,220))

            if ply:GetNWBool("WZ_InStorm", false) then
                draw.SimpleTextOutlined("IN STORM! MOVE TO SAFE ZONE", "WZ_HUD_Med", ScrW()/2, ScrH()*0.35, Color(255,80,80), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 1, Color(0,0,0,220))
            end
        end
    end)
    if not ok then
        hook.Remove("HUDPaint", "SlopmatchWZ_HUD")
        print("[Slopmatch WZ] HUD disabled: " .. tostring(err))
    end
end)
