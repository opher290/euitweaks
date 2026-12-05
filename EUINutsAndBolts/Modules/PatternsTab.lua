if EUI_CLIENT_BLOCKED then return end
-- Patterns shortcut: a side tab on the profession window, stacked above What's Training?'s own tab, that opens the
-- Patterns page of Crafter's Journal. Needs Crafter's Journal. Nothing of either addon is changed; this is one
-- extra tab that calls Crafter's Journal's public ShowMainFrame. Shown only while the profession window is open.
local ADDON, ns = ...

local mod = ns.RegisterModule("patternsTab", { name = "Patterns shortcut tab" })
local tab

local function isLoaded(name)
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return f and f(name) or false
end

-- Above What's Training?'s tab when it is there, else in the usual spot on the right edge of the window.
local function place()
    if not tab then return end
    local book = ProfessionsFrame
    tab:ClearAllPoints()
    local wt = _G.WhatsTrainingCraftingTab
    if wt and wt:IsShown() then
        tab:SetPoint("BOTTOMLEFT", wt, "TOPLEFT", 0, 2)
    else
        tab:SetPoint("BOTTOMLEFT", book, "BOTTOMRIGHT", 0, 10)
    end
    tab:SetFrameLevel(book.PortraitContainer:GetFrameLevel() - 9)
end

local function build()
    local book = _G.ProfessionsFrame
    if tab or not book then return end
    tab = CreateFrame("Frame", "EUINutsPatternsTab", book, "LargeSideTabButtonTemplate")
    tab:EnableMouse(true)
    if tab.SetFillToInterior then tab:SetFillToInterior(true) end
    tab:SetChecked(false)
    local icon = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("CraftersJournal", "IconTexture")
    tab.Icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Note_06")
    tab.tooltipText = "Crafter's Journal: Patterns"
    tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
        if button ~= "LeftButton" or not upInside then return end
        tab:SetChecked(false)
        local cj = _G.CraftersJournal
        if cj and cj.ShowMainFrame then cj:ShowMainFrame("patterns")
        else ns.Print("Crafter's Journal is not loaded.") end
    end)
    book:HookScript("OnShow", function()
        if ns.IsEnabled("patternsTab") then
            tab:Show()
            -- Wait a frame: What's Training? places its own tab as the window opens.
            RunNextFrame(place)
        end
    end)
    if book:IsShown() then tab:Show(); place() end
end

function mod:Install()
    if not isLoaded("CraftersJournal") then return end
    EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", build)
end

function mod:OnEnable()
    if tab and ProfessionsFrame and ProfessionsFrame:IsShown() then tab:Show(); place() end
end

function mod:OnDisable()
    if tab then tab:Hide() end
end
