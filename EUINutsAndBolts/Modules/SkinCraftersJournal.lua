if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: Crafter's Journal skin. Gives every Crafter's Journal window EllesmereUI's look, using only
-- EllesmereUI's public skinning API (EllesmereUI.RegisterSkin) through the shared skin helper (Skin.lua):
-- the main window with all its pages, the options window, the Auction House pieces (scan button, selling panel,
-- shopping list), the vendor and crafting panels and the confirmation dialogs. Frames are found by their public
-- names; nothing of Crafter's Journal is copied, moved or hidden, only painted.
local ADDON, ns = ...

local kit
local mod = ns.RegisterModule("skinCJ", { name = "Crafter's Journal skin" })


-- Frames --------------------------------------------------------------------------------------------------
-- Every window: the shell or flat panel, then a sweep for what is inside it.
local function window(k, f) k:Window(f) end

-- The scan button above the Auction House has a name; the shopping-list button next to it does not, so it is
-- found as the button anchored to the scan button.
local function auctionButtons()
  local scan = _G.CraftersJournalAHButton
  if not scan then return end
  kit:Button(scan)
  local parent = scan:GetParent()
  if not parent then return end
  for _, child in ipairs({ parent:GetChildren() }) do
    if child ~= scan and child:IsObjectType("Button") then
      local _, rel = child:GetPoint(1)
      if rel == scan then kit:Button(child) end
    end
  end
end

-- Only the popups Crafter's Journal attaches to other windows: the Auction House selling panel and shopping list,
-- the merchant panel, the crafting panel beside the profession window, and the confirmation dialog. Its own
-- main window, options window and investment windows are left as they are.
local ROOTS = {
  { name = "CraftersJournalAuctionSellPanel", paint = window },
  { name = "CraftersJournalShoppingMini", paint = window },
  { name = "CraftersJournalVendorPanel", paint = window },
  { name = "CraftersJournalCraftPanel", paint = window },
  { name = "CraftersJournalPostConfirm", paint = window },
}

local function ready(k)
  if not k:CanRun() then return end
  k:Track(ROOTS)
  auctionButtons()
  k:Watch(auctionButtons, "AUCTION_HOUSE_SHOW")
  if C_Timer then C_Timer.After(0.5, auctionButtons) end
end

kit = ns.SkinKit.New({
  key = "skinCJ", skinName = "Crafter's Journal", folder = "CraftersJournal",
  label = "Crafter's Journal", ready = ready,
})

function mod:OnEnable()
  -- Runs at login next to EllesmereUI's own setup, so wait one frame for it.
  C_Timer.After(0, function() kit:Start() end)
end

-- Painted frames keep their EllesmereUI look until a reload; we only stop watching.
function mod:OnDisable() kit:Stop("the original windows") end
