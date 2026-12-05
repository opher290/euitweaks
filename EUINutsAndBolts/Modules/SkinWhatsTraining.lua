if EUI_CLIENT_BLOCKED then return end
-- Skin for What's Training? (the /wt window, its spells page and its professions page), painted with
-- EllesmereUI's public skin API (EllesmereUI.RegisterSkin). Nothing of What's Training? is copied or moved,
-- only painted. Off until turned on in the Nuts & Bolts section; takes effect after a reload because EUI runs
-- skin callbacks once per session.
local ADDON, ns = ...

local FRAME = "WhatsTrainingFloatingFrame"
local mod = ns.RegisterModule("skinWhatsTraining", { name = "What's Training? skin" })

local skin -- the S table EUI hands us

ns.skinLog = ns.skinLog or {}
local log = {}
ns.skinLog.WhatsTraining = log

-- Runs one paint call; a failure is kept for /nuts status instead of stopping the rest.
local function safe(fn, ...)
    if not fn then log[#log + 1] = "missing call"; return end
    local ok, err = pcall(fn, ...)
    if not ok then log[#log + 1] = tostring(err) end
end

local function paintList(list)
    if not list then return end
    safe(skin.EditBox, list.searchBox)
    safe(skin.Dropdown, list.filterDropdown)
    if list.scroll and list.scroll.ScrollBar then safe(skin.ScrollBar, list.scroll.ScrollBar) end
end

local function paint()
    local f = _G[FRAME]
    log.frameFound = f ~= nil
    log.haveToolkit = skin ~= nil
    if not f or f.nutsSkinned or not skin then return false end
    f.nutsSkinned = true
    log.painted = true
    safe(skin.Shell, f)
    safe(skin.CloseButton, _G[FRAME .. "Close"])
    if f.Title then safe(skin.Font, f.Title) end
    local spells = f.spellsPage
    if spells then
        safe(skin.EditBox, spells.searchBox)
        if spells.scrollBar and spells.scrollBar.ScrollBar then safe(skin.ScrollBar, spells.scrollBar.ScrollBar) end
    end
    local prof = f.professionsPage
    if prof then paintList(prof.recipeList) end
    local toggle = _G[FRAME .. "ProfessionToggle"]
    if toggle then safe(skin.Button, toggle, { "Icon", "icon" }) end
    return true
end

-- The window is built the first time /wt is used, so look for it until it exists (about once a second,
-- stops for good as soon as it is painted).
local function watch()
    if paint() then return end
    local ticker
    ticker = C_Timer.NewTicker(1, function()
        if paint() then ticker:Cancel() end
    end)
end

-- EUI calls this once per session when third-party skinning is on for this addon.
function mod:Install()
    log.installed = true
    if not (EllesmereUI and EllesmereUI.RegisterSkin) then log.noRegisterSkin = true; return end
    log.registered = true
    EllesmereUI.RegisterSkin("WhatsTraining", function(S)
        skin = S
        log.toolkitApi = S.apiVersion
        watch()
    end)
end
