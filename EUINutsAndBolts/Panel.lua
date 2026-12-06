if EUI_CLIENT_BLOCKED then return end
-- The EllesmereUI options section for Nuts & Bolts, through EllesmereUI.RegisterPlugin.
-- EUI only lets a plugin add a section of its own, so these pages sit under their own header in the sidebar.
local ADDON, ns = ...

local PLUGIN_ID = "EUINutsAndBolts"

local function buildQoL(pageName, parent, yOffset)
    local W = EllesmereUI.Widgets
    local y = yOffset
    local _, h
    _, h = W:SectionHeader(parent, "MOUNTS", y); y = y - h
    local hasML = ns.modules.mountLogic ~= nil
    if hasML then
        local ML = function() return ns.Config("mountLogic") end
        local mountRow
        mountRow, h = W:DualRow(parent, y,
            { type = "toggle", text = "Mount Logic",
              tooltip = "One key summons a random mount, or dismounts you when mounted. Not in combat.",
              getValue = function() return ns.IsEnabled("mountLogic") end,
              setValue = function(v)
                  ns.SetEnabled("mountLogic", v)
                  if ns.modules.mountLogic.Apply then ns.modules.mountLogic.Apply() end
                  EllesmereUI:RefreshPage()
              end },
            { type = "label", text = "Mount Logic Binding",
              tooltip = "The key Mount Logic uses. Turn Mount Logic on to set it." }
        );  y = y - h
        local rgn = mountRow._rightRegion
        if not EllesmereUI._prebuilding then
            local kbBtn, refresh
            kbBtn, refresh = EllesmereUI.BuildKeybindButton(rgn, {
                w = 140, h = 30, font = 13, wheel = true, mouse = true,
                get = function() return ML().key or nil end,
                set = function(v)
                    ML().key = v or false
                    ns.modules.mountLogic.Apply()
                end,
                tooltip = "Left-click, then press a key or scroll.\nRight-click to unbind.",
            })
            EllesmereUI.PanelPP.Point(kbBtn, "RIGHT", rgn, "RIGHT", -20, 0)
            local function dim()
                local on = ns.IsEnabled("mountLogic")
                kbBtn:SetAlpha(on and 1 or 0.35)
                kbBtn:EnableMouse(on and true or false)
            end
            dim()
            EllesmereUI.RegisterWidgetRefresh(function() refresh(); dim() end)
        end
        EllesmereUI.BuildInlineCog(mountRow._leftRegion, {
            title = "Mount Logic Settings",
            rows = {
                { type="toggle", label="Favorites per Character",
                  tooltip="Off: one favourites list for the whole account. On: this character keeps its own.",
                  get=function() return ML().favsOwn end,
                  set=function(v) ML().favsOwn = v and true or false; ns.MountFavChanged() end },
                { type="toggle", label="Equip Carrot on a Stick When Mounting",
                  tooltip="Equips the carrot from your bags while mounted and puts your gear back when you dismount. Never in combat.",
                  get=function() return ns.IsEnabled("carrot") end,
                  set=function(v) ns.SetEnabled("carrot", v); EllesmereUI:RefreshPage() end },
                { type="dropdown", label="When Both Trinket Slots Are Full, Replace",
                  values={ [13] = "Top Trinket", [14] = "Bottom Trinket" },
                  order={ 13, 14 },
                  get=function() return ns.Config("carrot").trinket end,
                  set=function(v) ns.Config("carrot").trinket = v end,
                  disabled=function() return not ns.IsEnabled("carrot") end,
                  disabledTooltip="Equip Carrot on a Stick When Mounting" },
                { type="dropdown", label="Mount Pool",
                  values={ auto = "Favorites, Else Any", favsOnly = "Favorites Only", any = "Any Usable (Ignore Favorites)" },
                  order={ "auto", "favsOnly", "any" },
                  get=function() return ML().pool end,
                  set=function(v) ML().pool = v end },
                { type="button", label="Choose Favorite Mounts...",
                  tooltip="Choose favourites, and drag a Mount Button onto your action bars.",
                  action=function() ns.ShowMountFavoritesPopup() end },
                { type="toggle", label="Dismount When You Sit",
                  tooltip="Sitting (/sit) while mounted dismounts you first, so you can sit at a campfire. Not in combat.",
                  get=function() return ML().sitDismount end,
                  set=function(v) ML().sitDismount = v and true or false; ns.modules.mountLogic.Apply() end },
                { type="toggle", label="Print a Message When Gear Is Swapped",
                  get=function() return ns.Config("carrot").announce end,
                  set=function(v) ns.Config("carrot").announce = v end },
            },
            disabled = function() return not ns.IsEnabled("mountLogic") end,
            disabledTooltip = "Mount Logic",
        })
    end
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
    if msg and msg:lower():match("^%s*sitdebug") then
        ns.sitDebugOn = not ns.sitDebugOn
        if ns.MountSitDebug then ns.MountSitDebug(ns.sitDebugOn) end
        ns.Print("sit debug " .. (ns.sitDebugOn and "on: type /sit, and it prints which route saw it" or "off"))
        return
    end
    if msg and msg:lower():match("^%s*status") then
        local keys = { "mountLogic", "mountStars", "lfgTabs", "skinLFG", "skinCJ", "skinAuctionator" }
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
