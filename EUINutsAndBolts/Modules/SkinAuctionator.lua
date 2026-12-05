if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: Auctionator skin. Gives the tabs and buttons Auctionator adds to the Auction House window
-- EllesmereUI's look, using only EllesmereUI's public skinning API (EllesmereUI.RegisterSkin).
-- Frames are found by their public names; nothing of Auctionator is copied, and nothing is moved except the
-- tab row, which is spaced out to fit the flat tab look.
local ADDON, ns = ...

local kit
local hooked = false

local mod = ns.RegisterModule("skinAuctionator", { name = "Auctionator skin" })


-- Frames --------------------------------------------------------------------------------------------------
-- Every tab along the bottom, Blizzard's and Auctionator's alike, so the row looks like one piece. The
-- vanilla tabs overlap each other to hide their art; flat tabs sit side by side with a small gap.
local function skinTabs()
  local af = _G.AuctionFrame
  if not af then return end
  local prev
  for i = 1, (af.numTabs or 0) do
    local tab = _G["AuctionFrameTab" .. i]
    if tab then
      kit:Tab(tab)
      local text = tab.GetFontString and tab:GetFontString()
      tab:SetWidth(math.max(70, (text and text:GetStringWidth() or 40) + 28))
      if prev then
        tab:ClearAllPoints()
        tab:SetPoint("LEFT", prev, "RIGHT", 3, 0)
      end
      prev = tab
    end
  end
end

-- The modern Auction House (Buy / Sell / Auctions). EllesmereUI skins its own three tabs and picks the active one
-- by comparing each tab's displayMode with the window's. Auctionator adds four more tabs to that row, so they get
-- the same flat tab, the same selection rule, and the first tab's height, gap and width.
local AUCTIONATOR_TABS = { "Shopping", "Selling", "Cancelling", "Auctionator" }
local tabHooked = false
local function skinModernTabs()
  local f = _G.AuctionHouseFrame
  local first = _G.AuctionHouseFrameBuyTab
  if not (f and first) then return end
  local native = { [first] = true, [_G.AuctionHouseFrameSellTab or 0] = true, [_G.AuctionHouseFrameAuctionsTab or 0] = true }
  local list, seen = {}, {}
  local function add(t)
    if t and not native[t] and not seen[t] then seen[t] = true; list[#list + 1] = t end
  end
  for _, name in ipairs(AUCTIONATOR_TABS) do add(_G["AuctionatorTabs_" .. name]) end
  for _, t in ipairs(type(f.Tabs) == "table" and f.Tabs or {}) do add(t) end
  if #list == 0 then return end
  -- Same gap as between EllesmereUI's own tabs.
  local last = _G.AuctionHouseFrameAuctionsTab or first
  local pt, _, _, gx = last:GetPoint(1)
  local prev = last
  local mode = (f.GetDisplayMode and f:GetDisplayMode()) or nil
  for _, tab in ipairs(list) do
    kit:Tab(tab)
    local text = tab.GetFontString and tab:GetFontString()
    tab:SetHeight(first:GetHeight())
    tab:SetWidth(math.max(first:GetWidth(), (text and text:GetStringWidth() or 40) + 28))
    tab:ClearAllPoints()
    tab:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", (pt and pt == "LEFT" or pt == "BOTTOMLEFT") and gx or 0, 0)
    prev = tab
    if tab.displayMode ~= nil and kit.S.SetTabSelection then
      pcall(kit.S.SetTabSelection, tab, mode ~= nil and tab.displayMode == mode)
    end
  end
  if not tabHooked and type(f.SetDisplayMode) == "function" then
    tabHooked = true
    hooksecurefunc(f, "SetDisplayMode", function() if kit:CanRun() then C_Timer.After(0, skinModernTabs) end end)
  end
end

-- Auctionator's pages and dialogs are global frames named after each page. Each gets the full sweep: buttons,
-- edit boxes, check boxes, drop-downs, scroll bars and ornate panels.
local PAGES = { "AuctionatorShoppingFrame", "AuctionatorSellingFrame", "AuctionatorCancellingFrame",
  "AuctionatorConfigFrame", "AuctionatorBuyFrame", "AuctionatorBuyCommodityFrame", "AuctionatorBuyItemFrame",
  "AuctionatorSaleItemFrame", "AuctionatorShoppingListsFrame", "AuctionatorExportListFrame", "AuctionatorImportListFrame" }

local function skinAuctionator()
  if not kit:HasTargets() then return end
  skinTabs()
  skinModernTabs()
  for _, name in ipairs(PAGES) do
    if _G[name] then kit:Scan(_G[name]) end
  end
end

local function skinAll()
  if not kit:CanRun() then return end
  skinAuctionator()
end

local function applySoon()
  skinAll()
  if C_Timer and C_Timer.After then
    -- Both addons build their pieces when the window opens, one frame or a few tenths later.
    C_Timer.After(0.3, skinAll)
    C_Timer.After(1, skinAll)
  end
end

local function ready(k)
  if not k:CanRun() then return end
  applySoon()
  k:Watch(applySoon, "AUCTION_HOUSE_SHOW")
  if hooked then return end
  hooked = true
  -- Tab clicks reveal Auctionator pages that were hidden until now.
  if _G.AuctionFrameTab_OnClick then
    hooksecurefunc("AuctionFrameTab_OnClick", function() if kit:CanRun() then skinAll() end end)
  end
end

kit = ns.SkinKit.New({
  key = "skinAuctionator", skinName = "Auctionator", folder = "Auctionator", label = "Auctionator", ready = ready,
})

function mod:OnEnable()
  -- Runs at login next to EllesmereUI's own setup, so wait one frame for it.
  C_Timer.After(0, function() kit:Start() end)
end

-- Painted frames keep their EllesmereUI look until a reload; we only stop watching.
function mod:OnDisable() kit:Stop("the vanilla buttons and tabs") end
