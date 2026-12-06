if EUI_CLIENT_BLOCKED then return end
-- The EllesmereUI options section for Nuts & Bolts, through EllesmereUI.RegisterPlugin.
-- EUI only lets a plugin add a section of its own, so these pages sit under their own header in the sidebar.
local ADDON, ns = ...

local PLUGIN_ID = "EUINutsAndBolts"

local function buildQoL(pageName, parent, yOffset)
    local W = EllesmereUI.Widgets
    local y = yOffset
    local _, h
    _, h = W:SectionHeader(parent, "CARROT ON A STICK", y); y = y - h
    _, h = W:Toggle(parent, "Equip Carrot on a Stick when mounting", y,
        function() return ns.IsEnabled("carrot") end,
        function(v) ns.SetEnabled("carrot", v); EllesmereUI:RefreshPage() end,
        "Equips the carrot from your bags while mounted and puts your gear back when you dismount. Never in combat.")
    y = y - h
    _, h = W:Dropdown(parent, "When both trinket slots are full, replace the", y,
        { [13] = "Top trinket", [14] = "Bottom trinket" },
        function() return ns.Config("carrot").trinket end,
        function(v) ns.Config("carrot").trinket = v end,
        { 13, 14 })
    y = y - h
    _, h = W:Toggle(parent, "Print a message when gear is swapped", y,
        function() return ns.Config("carrot").announce end,
        function(v) ns.Config("carrot").announce = v end)
    y = y - h
    _, h = W:Toggle(parent, "Show favourite stars in the Mounts tab", y,
        function() return ns.IsEnabled("mountStars") end,
        function(v) ns.SetEnabled("mountStars", v); EllesmereUI:RefreshPage() end,
        "Adds a star to every mount in the Mounts list. Click it to add or remove the mount from your favourites.")
    y = y - h
    _, h = W:SectionHeader(parent, "SKINS", y); y = y - h
    _, h = W:Toggle(parent, "Skin LFG Forever with EllesmereUI", y,
        function() return ns.IsEnabled("skinLFG") end,
        function(v) ns.SetEnabled("skinLFG", v); EllesmereUI:RefreshPage() end,
        "Gives the /lfg window EllesmereUI's look. Needs LFG Forever. Reload the UI after turning it off.")
    y = y - h
    _, h = W:Toggle(parent, "Skin Crafter's Journal popups with EllesmereUI", y,
        function() return ns.IsEnabled("skinCJ") end,
        function(v) ns.SetEnabled("skinCJ", v); EllesmereUI:RefreshPage() end,
        "Skins the popups Crafter's Journal attaches to the profession window, the auction house and merchants. Needs Crafter's Journal.")
    y = y - h
    _, h = W:Toggle(parent, "Skin Auctionator with EllesmereUI", y,
        function() return ns.IsEnabled("skinAuctionator") end,
        function(v) ns.SetEnabled("skinAuctionator", v); EllesmereUI:RefreshPage() end,
        "Skins Auctionator's tabs, buttons and lists in the auction house. Needs Auctionator.")
    y = y - h
    _, h = W:SectionHeader(parent, "BLIZZARD SKINS+ TWEAKS", y); y = y - h
    _, h = W:Toggle(parent, "Match the Looking For Group and Progress Legacy tabs to the profession window", y,
        function() return ns.IsEnabled("lfgTabs") end,
        function(v) ns.SetEnabled("lfgTabs", v); EllesmereUI:RefreshPage() end,
        "Gives the three side tabs of the regular Looking For Group window and the Progress Legacy window the same full frame as the profession window's tabs. Reload the UI after turning it off.")
    y = y - h
    return math.abs(y)
end

local function register()
    if not (EllesmereUI and EllesmereUI.RegisterPlugin) then return end
    EllesmereUI.RegisterPlugin(PLUGIN_ID, {
        label = "Nuts & Bolts",
        modules = {
            {
                key = "QoL",
                title = "Quality of Life",
                description = "Extra quality-of-life options. Everything is off until you turn it on.",
                pages = { "General" },
                buildPage = buildQoL,
            },
        },
    })
end

register()

SLASH_EUINUTSANDBOLTS1 = "/nuts"
SlashCmdList.EUINUTSANDBOLTS = function(msg)
    if msg and msg:lower():match("^%s*status") then
        local keys = { "mountStars", "lfgTabs", "skinLFG", "skinCJ", "skinAuctionator" }
        for _, key in ipairs(keys) do
            ns.Print(key .. ": " .. (ns.IsEnabled(key) and "on" or "off"))
        end
        ns.Print("EUI RegisterSkin: " .. tostring(EllesmereUI and EllesmereUI.RegisterSkin ~= nil))
        for addon, log in pairs(ns.skinLog or {}) do
            local parts = {}
            for k, v in pairs(log) do
                if type(k) == "number" then parts[#parts + 1] = "error: " .. v
                elseif type(v) == "table" then
                    local c = {}
                    for ck, cv in pairs(v) do c[#c + 1] = ck .. "=" .. cv end
                    table.sort(c)
                    parts[#parts + 1] = k .. "{" .. table.concat(c, ",") .. "}"
                else parts[#parts + 1] = k .. "=" .. tostring(v) end
            end
            ns.Print(addon .. ": " .. (#parts > 0 and table.concat(parts, "; ") or "nothing recorded"))
        end
        return
    end
    if EllesmereUI and EllesmereUI.OpenPlugin then EllesmereUI.OpenPlugin(PLUGIN_ID) end
end
