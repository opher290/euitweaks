if EUI_CLIENT_BLOCKED then return end
-- Looking For Group side tabs: EllesmereUI's Blizzard Skins+ fades the metal background of the vanilla Group
-- Finder's three side tabs and draws a dark rim, which leaves them hollow next to the profession window's tabs
-- (full ornate frame). This puts the stock frame back on those three tabs. Independent of LFG Forever.
local ADDON, ns = ...

local mod = ns.RegisterModule("lfgTabs", { name = "Looking For Group tabs" })
local KEYS = { "ListingTab", "BrowsingTab", "WhoListingTab" }
local frame

local function restoreTab(tab, selected)
    if not tab then return end
    if tab.Background then tab.Background:SetAlpha(1) end
    -- EUI keeps the selected art on every tab and hides it under its dark rim; with the rim gone, only the
    -- tab that is the current view may show it.
    if tab.SelectedTexture then
        tab.SelectedTexture:SetVertexColor(1, 1, 1)
        tab.SelectedTexture:SetShown(selected)
    end
    for _, r in ipairs({ tab:GetRegions() }) do
        if r ~= tab.SelectedTexture and r.GetAtlas and r:GetAtlas() == "common-sidetab-hover" then
            local cr, cg, cb = r:GetVertexColor()
            if cr == 0 and cg == 0 and cb == 0 then r:Hide() end
        end
    end
end

local function restoreAll()
    if not (frame and ns.IsEnabled("lfgTabs")) then return end
    for i, key in ipairs(KEYS) do pcall(restoreTab, frame[key], frame.selectedTab == i) end
end

local function build()
    frame = _G.LFGParentFrame
    if not frame then return end
    frame:HookScript("OnShow", function()
        restoreAll()
        -- EUI paints its own tab look as the window opens and again a moment later.
        C_Timer.After(0.4, restoreAll)
        C_Timer.After(1.5, restoreAll)
    end)
    if frame:IsShown() then restoreAll() end
end

function mod:Install()
    EventUtil.ContinueOnAddOnLoaded("Blizzard_GroupFinder_VanillaStyle", build)
end

function mod:OnEnable() restoreAll() end
-- The faded look returns with the next reload; nothing to undo live.
function mod:OnDisable() end
