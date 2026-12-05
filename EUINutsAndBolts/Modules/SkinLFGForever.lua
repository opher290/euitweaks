if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: LFG Forever skin. Gives the /lfg window (filters, group list, whispers, player ratings, raid
-- manager) EllesmereUI's look through its public skin API and the shared skin helper (Skin.lua). Frames are found
-- by their public name and only painted. The window is built the first time /lfg is used, so it is watched for.
local ADDON, ns = ...

local kit
local mod = ns.RegisterModule("skinLFG", { name = "LFG Forever skin" })

-- Inset panels (the filter column and the list column are InsetFrameTemplate: a marble Bg and a nine-slice edge)
-- and tab strips (TabSystem), found by their template keys while walking the window.
local function extras(k, f, depth)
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
        end
        extras(k, c, depth + 1)
    end
end

local function window(k, f)
    k:Window(f)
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
