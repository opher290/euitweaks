if EUI_CLIENT_BLOCKED then return end
-- Looking For Group side tabs: EllesmereUI's Blizzard Skins+ fades the metal background of the vanilla Group
-- Finder's three side tabs and draws a dark rim, which leaves them hollow next to the profession window's tabs
-- (full ornate frame). This puts the stock frame back on those three tabs. Independent of LFG Forever.
local ADDON, ns = ...

local mod = ns.RegisterModule("lfgTabs", { name = "Side tab frames" })

-- Windows whose three side tabs EUI dresses in its house style: the addon that loads them, the frame, and the tab
-- keys in view order. selected(frame, i, tab) says which tab is the current view (nil when unknown).
local WINDOWS = {
    { addon = "Blizzard_GroupFinder_VanillaStyle", frame = "LFGParentFrame",
      keys = { "ListingTab", "BrowsingTab", "WhoListingTab" },
      selected = function(f, i) return f.selectedTab == i end },
    { addon = "Blizzard_LegacySystem", frame = "LegacySystemFrame",
      keys = { "LegacyRewardTrackTab", "LegacyChallengeTab", "LegacyTreeTab" },
      selected = function(_, _, tab)
          if tab.GetChecked then local ok, v = pcall(tab.GetChecked, tab); if ok then return v and true or false end end
          if tab.isChecked ~= nil then return tab.isChecked and true or false end
      end },
}

local function restoreTab(tab, selected)
    if not tab then return end
    if tab.Background then tab.Background:SetAlpha(1) end
    -- EUI keeps the selected art on every tab and hides it under its dark rim; with the rim gone, only the
    -- tab that is the current view may show it.
    if tab.SelectedTexture then
        tab.SelectedTexture:SetVertexColor(1, 1, 1)
        if selected ~= nil then tab.SelectedTexture:SetShown(selected) end
    end
    for _, r in ipairs({ tab:GetRegions() }) do
        if r ~= tab.SelectedTexture and r.GetAtlas and r:GetAtlas() == "common-sidetab-hover" then
            local cr, cg, cb = r:GetVertexColor()
            if cr == 0 and cg == 0 and cb == 0 then r:Hide() end
        end
    end
end

local restore
local hooked = setmetatable({}, { __mode = "k" })

-- Switching view re-checks the tabs and EUI repaints its styling on the new view, so each tab's own SetChecked
-- (and the window's selectedTab change) triggers one debounced restore a frame later.
local function watch(w, tab)
    if hooked[tab] then return end
    hooked[tab] = true
    local pending
    local function again()
        if pending then return end
        pending = true
        C_Timer.After(0, function() pending = false; restore(w) end)
        C_Timer.After(0.3, function() restore(w) end)
    end
    if tab.SetChecked then hooksecurefunc(tab, "SetChecked", again) end
    if tab.Show then hooksecurefunc(tab, "Show", again) end
end

restore = function(w)
    local f = _G[w.frame]
    if not (f and ns.IsEnabled("lfgTabs")) then return end
    for i, key in ipairs(w.keys) do
        local tab = f[key]
        if tab then
            watch(w, tab)
            pcall(restoreTab, tab, w.selected(f, i, tab))
        end
    end
end

local function build(w)
    local f = _G[w.frame]
    if not f then return end
    f:HookScript("OnShow", function()
        restore(w)
        -- EUI paints its own tab look as the window opens and again a moment later.
        C_Timer.After(0.4, function() restore(w) end)
        C_Timer.After(1.5, function() restore(w) end)
    end)
    if f:IsShown() then restore(w) end
end

function mod:Install()
    for _, w in ipairs(WINDOWS) do
        EventUtil.ContinueOnAddOnLoaded(w.addon, function() build(w) end)
    end
end

function mod:OnEnable()
    for _, w in ipairs(WINDOWS) do restore(w) end
end
-- The faded look returns with the next reload; nothing to undo live.
function mod:OnDisable() end
