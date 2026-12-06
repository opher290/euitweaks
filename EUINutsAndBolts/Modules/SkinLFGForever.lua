if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: LFG Forever skin. Gives the /lfg window (filters, group list, whispers, player ratings, raid
-- manager) EllesmereUI's look through its public skin API and the shared skin helper (Skin.lua). Frames are found
-- by their public name and only painted. The window is built the first time /lfg is used, so it is watched for.
local ADDON, ns = ...

local kit
local mod = ns.RegisterModule("skinLFG", { name = "LFG Forever skin" })

-- Result list: the Groups / Players header bars and the result rows are Blizzard browse-entry templates, pooled.
-- Same treatment EUI gives its own Group Finder list: ornate bar replaced by a dark fill, gold title, flat washes.
local function paintRow(k, row)
    k:Once(row, "browserow", function(r)
        local bg, hl, sel = r.ResultBG, r.Highlight, r.Selected
        if r.CategoryLabel then
            if bg then
                bg:SetAlpha(0)
                local fill = r:CreateTexture(nil, "BACKGROUND")
                fill:SetColorTexture(0.08, 0.08, 0.08, 0.92)
                fill:SetAllPoints(bg)
            end
            if hl then hl:SetColorTexture(1, 1, 1, 0.05) end
            k.S.Font(r.CategoryLabel, 0.95, 0.78, 0.32)
            return
        end
        local atlas = bg and bg.GetAtlas and bg:GetAtlas()
        if bg and (not atlas or tostring(atlas):lower():find("button-list-", 1, true)) then bg:SetAlpha(0) end
        if hl then hl:SetColorTexture(1, 1, 1, 0.1) end
        if sel then sel:SetColorTexture(1, 1, 1, 0.15) end
    end)
end

local function findScrollBoxes(f, depth, out)
    if depth > 8 then return end
    for _, c in ipairs({ f:GetChildren() }) do
        if c.ForEachFrame and c.GetScrollTarget then out[#out + 1] = c end
        findScrollBoxes(c, depth + 1, out)
    end
end

local rowTicker
local extras, slimButtons
local function watchRows(k, f)
    if rowTicker then return end
    local boxes = {}
    findScrollBoxes(f, 0, boxes)
    if #boxes == 0 then return end
    local beat = 0
    rowTicker = C_Timer.NewTicker(0.5, function()
        if not (k:CanRun() and f:IsVisible()) then return end
        -- The filter column and its drop-downs are built after the window first shows (and rebuilt on tab or
        -- language changes), so walk the window again every couple of seconds; painted frames cost a lookup.
        beat = beat + 1
        if beat % 4 == 1 then
            pcall(k.Scan, k, f, 0)
            pcall(extras, k, f, 0)
            pcall(slimButtons, k, f)
        end
        for _, box in ipairs(boxes) do
            pcall(box.ForEachFrame, box, function(row) paintRow(k, row) end)
        end
    end)
end

-- Inset panels (the filter column and the list column are InsetFrameTemplate: a marble Bg and a nine-slice edge)
-- and tab strips (TabSystem), found by their template keys while walking the window.
-- Tab strip: the toolkit paints each tab, and the selected one is told from the tab system's own state.
local function tabSelected(ts, tab)
    if ts.selectedTabID ~= nil and tab.tabID ~= nil then return ts.selectedTabID == tab.tabID end
    if tab.IsSelected then
        local ok, v = pcall(tab.IsSelected, tab)
        if ok and v then return true end
    end
    if tab.isSelected then return true end
    return tab.IsEnabled and not tab:IsEnabled() or false
end

local function syncTabs(S, ts)
    for _, tab in ipairs({ ts:GetChildren() }) do
        local on = tabSelected(ts, tab)
        if S.SetTabSelection then pcall(S.SetTabSelection, tab, on) end
        -- Tab text: white when selected, soft grey otherwise (the stock disabled colour is nearly invisible here).
        local lab = tab.Text or (tab.GetFontString and tab:GetFontString())
        if lab and lab.SetTextColor then
            local v = on and 1 or 0.75
            lab:SetTextColor(v, v, v)
        end
    end
end

extras = function(k, f, depth)
    local S = k.S
    if depth > 7 then return end
    for _, c in ipairs({ f:GetChildren() }) do
        if c.NineSlice and c.Bg and S.Inset then
            k:Once(c, "inset", function(fr) S.Inset(fr) end)
        end
        local ts = c.TabSystem
        if ts and S.Tab then
            for _, tab in ipairs({ ts:GetChildren() }) do
                if tab.GetObjectType and tab:GetObjectType() == "Button" then k:Tab(tab) end
            end
            k:Once(ts, "tabsync", function(sys)
                if sys.SetTab then hooksecurefunc(sys, "SetTab", function() syncTabs(S, sys) end) end
            end)
            pcall(syncTabs, S, ts)
        end
        extras(k, c, depth + 1)
    end
end

-- Vanilla buttons are slim; LFG Forever's Search and Role Check are about a third taller. Trimmed once, centred
-- on the row so nothing moves.
slimButtons = function(k, f)
    local panel = f.Content and f.Content.FilterPanel
    if not panel then return end
    local dd = panel.CategoryDropdown or panel.ActivityDropdown
    local function target()
        local h = dd and dd:GetHeight() or 0
        if h < 20 or h > 40 then h = 25 end
        return h
    end
    local report = {}
    for _, name in ipairs({ "SearchButton", "RoleCheckButton" }) do
        local b = panel[name]
        if b then
            -- Same height as the drop-downs beside them, as in the stock window. The addon sizes these buttons
            -- again on layout, so the height is re-asserted whenever it changes.
            k:Once(b, "slimhook", function(btn)
                local busy = false
                local function fit()
                    if busy then return end
                    busy = true
                    local h = target()
                    if math.abs((btn:GetHeight() or 0) - h) > 0.5 then btn:SetHeight(h) end
                    busy = false
                end
                hooksecurefunc(btn, "SetHeight", fit)
                hooksecurefunc(btn, "SetSize", fit)
                btn:HookScript("OnSizeChanged", fit)
            end)
            local h = target()
            if math.abs((b:GetHeight() or 0) - h) > 0.5 then b:SetHeight(h) end
            report[#report + 1] = name .. "=" .. string.format("%.0f", b:GetHeight() or 0)
        end
    end
    k.log.heights = table.concat(report, ",") .. ",dropdown=" .. string.format("%.0f", target())
end

local function window(k, f)
    k:Window(f, { topBar = true })
    local c, S = f.Content, k.S
    if c and S then
        -- Same steps as EUI's own Professions window: fade the portrait frame's metal edge and fill, house
        -- title font in white, close button.
        pcall(function() if c.NineSlice and S.FadeNineSlice then S.FadeNineSlice(c.NineSlice) end end)
        pcall(function() if S.FadeRegions then S.FadeRegions(c) end end)
        pcall(function()
            local title = (c.TitleContainer and c.TitleContainer.TitleText) or c.TitleText
            if title then S.Font(title); S.White(title) end
        end)
        if c.PortraitContainer then pcall(c.PortraitContainer.SetAlpha, c.PortraitContainer, 0) end
    end
    k:Close(f.CloseButton)
    k:Scan(f, 0)
    pcall(extras, k, f, 0)
    pcall(watchRows, k, f)
    pcall(slimButtons, k, f)
end

-- The vanilla Group Finder's three side tabs: EUI fades their metal background and draws a dark rim, which leaves
-- them looking hollow. They are put back to the stock look LFG Forever's own tabs and the profession window's tabs
-- have: the background and glow restored, and EUI's rim hidden.
local function restoreTab(tab)
    if not tab then return end
    if tab.Background then tab.Background:SetAlpha(1) end
    if tab.TabGlow then tab.TabGlow:SetVertexColor(1, 1, 1, 1) end
    if tab.SelectedTexture then tab.SelectedTexture:SetVertexColor(1, 1, 1) end
    for _, r in ipairs({ tab:GetRegions() }) do
        if r ~= tab.SelectedTexture and r.GetAtlas and r:GetAtlas() == "common-sidetab-hover" then
            local cr, cg, cb = r:GetVertexColor()
            if cr == 0 and cg == 0 and cb == 0 then r:Hide() end
        end
    end
end

local function restoreVanillaTabs(k, f)
    for _, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do
        pcall(restoreTab, f[key])
    end
    C_Timer.After(1.5, function()
        for _, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do pcall(restoreTab, f[key]) end
    end)
end

local ROOTS = {
    { name = "LFGForeverFrame", paint = window },
    { name = "LFGParentFrame", paint = restoreVanillaTabs },
}

local function ready(k)
  if not k:CanRun() then return end
  k:Track(ROOTS)
end

kit = ns.SkinKit.New({
  key = "skinLFG", skinName = "LFG Forever", folder = "LFGForever", label = "LFG Forever", ready = ready,
  -- The 32 px role and class boxes: EUI's own Forever Group Finder skin passes exactly these.
  checkOpts = { borderInset = 4, hover = 0.18 }, goldLabels = true,
})

function mod:OnEnable()
  C_Timer.After(0, function() kit:Start() end)
end

-- Painted frames keep their EllesmereUI look until a reload; we only stop watching.
function mod:OnDisable() kit:Stop("the original window") end
