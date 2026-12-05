if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: LFG Forever skin. Gives the /lfg window (filters, group list, whispers, player ratings, raid
-- manager) EllesmereUI's look through its public skin API and the shared skin helper (Skin.lua). Frames are found
-- by their public name and only painted. The window is built the first time /lfg is used, so it is watched for.
local ADDON, ns = ...

local kit
local mod = ns.RegisterModule("skinLFG", { name = "LFG Forever skin" })

local function window(k, f)
  k:Window(f)
  local c = f.Content
  if c and k.S then
    -- The window body is Blizzard's portrait frame; fade its metal edge and fill so the shell shows through.
    pcall(function() if c.NineSlice and k.S.FadeNineSlice then k.S.FadeNineSlice(c.NineSlice) end end)
    pcall(function() if k.S.FadeRegions then k.S.FadeRegions(c) end end)
  end
  k:Close(f.CloseButton)
  k:Scan(f, 0)
end

local ROOTS = { { name = "LFGForeverFrame", paint = window } }

local function ready(k)
  if not k:CanRun() then return end
  k:Track(ROOTS)
end

kit = ns.SkinKit.New({
  key = "skinLFG", skinName = "LFG Forever", folder = "LFGForever", label = "LFG Forever", ready = ready,
})

function mod:OnEnable()
  C_Timer.After(0, function() kit:Start() end)
end

-- Painted frames keep their EllesmereUI look until a reload; we only stop watching.
function mod:OnDisable() kit:Stop("the original window") end
