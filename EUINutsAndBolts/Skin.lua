if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: shared helper for the addon skins (Crafter's Journal, Auctionator, ...). Every skin used to
-- carry its own copy of the same plumbing; this holds it once, and adds the one thing none of them had: a sweep
-- that finds every button, scroll bar, tab, close button, check box, edit box, slider and ornate panel inside a
-- frame and gives each one EllesmereUI's house look, through EllesmereUI's public skinning toolkit
-- (EllesmereUI.RegisterSkin). Nothing of EllesmereUI or of the skinned addons is copied; frames are only painted.
-- Whatever the toolkit cannot paint (art an addon sets again later, round "blue" icons) is muted here instead, so
-- no leftover texture of the other addon shows through.
local ADDON, ns = ...

local Kit = {}
Kit.__index = Kit
ns.SkinKit = Kit

local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
local floor = math.floor

local function hasEUI() return _G.EllesmereUI ~= nil and _G.EllesmereUI.RegisterSkin ~= nil end

-- Muted art ----------------------------------------------------------------------------------------------
-- A muted region stays invisible even when its owner sets its texture again (RestedXP does that on every theme
-- reload). The hook only re-applies alpha, so it cannot loop.
local muted = setmetatable({}, { __mode = "k" })
local function mute(region)
  if not region or muted[region] or not region.SetAlpha then return end
  muted[region] = true
  region:SetAlpha(0)
  for _, method in ipairs({ "SetTexture", "SetAtlas", "SetVertexColor", "SetColorTexture" }) do
    if region[method] then
      hooksecurefunc(region, method, function(self) if muted[self] then self:SetAlpha(0) end end)
    end
  end
end
Kit.Mute = mute

local STATES = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture",
  "GetCheckedTexture", "GetDisabledCheckedTexture" }
-- Mutes the art a button gets from SetNormalTexture and friends. keepHighlight leaves the hover glow alone.
local function muteStates(btn, keepHighlight)
  for _, getter in ipairs(STATES) do
    if not (keepHighlight and getter == "GetHighlightTexture") and btn[getter] then
      local ok, tex = pcall(btn[getter], btn)
      if ok and tex then mute(tex) end
    end
  end
end

Kit.MuteStates = muteStates

-- Paths we recognise as another addon's or Blizzard's red/gold art, for telling what a button is.
local function texPath(tex)
  if not tex or not tex.GetTexture then return "" end
  local ok, v = pcall(tex.GetTexture, tex)
  return ok and type(v) == "string" and v:lower() or ""
end
local function atlasName(tex)
  if not tex or not tex.GetAtlas then return "" end
  local ok, v = pcall(tex.GetAtlas, tex)
  return ok and type(v) == "string" and v:lower() or ""
end
local function stateArt(btn)
  local t = btn.GetNormalTexture and btn:GetNormalTexture()
  return texPath(t) .. " " .. atlasName(t)
end

-- A kit per skin ---------------------------------------------------------------------------------------------
-- opts: key (module key), skinName (name in EllesmereUI's list), folder (addon folder the skin needs, or a list),
--       label (what to call it in messages), blocker (optional extra check returning text, style),
--       ready (function(kit) run once EllesmereUI hands over its toolkit and on every later start)
function Kit.New(opts)
  local k = setmetatable({}, Kit)
  k.opts = opts
  k.skinned = setmetatable({}, { __mode = "k" })
  k.pending = {}
  -- Kept for /nuts status: what ran, what failed.
  ns.skinLog = ns.skinLog or {}
  k.log = { counts = {} }
  ns.skinLog[opts.key] = k.log
  return k
end

function Kit:Folders()
  local f = self.opts.folder
  return type(f) == "table" and f or { f }
end

function Kit:HasTargets()
  for _, folder in ipairs(self:Folders()) do
    if isLoaded and isLoaded(folder) then return true end
  end
  return false
end

function Kit:EuiOff()
  return self.S ~= nil and self.S.IsEnabled and not self.S.IsEnabled()
end

-- What a module row says when the switch is on but the skin cannot run. Nil when it can.
function Kit:Blocker()
  if self.opts.blocker then
    local text, style = self.opts.blocker()
    if text then return text, style end
  end
  if not self:HasTargets() then return self.opts.label .. " not loaded", "warn" end
  if not hasEUI() then return "EllesmereUI not loaded", "warn" end
  if self:EuiOff() then return "Off in EllesmereUI's addon skins", "warn" end
end

function Kit:CanRun()
  return self.S ~= nil and ns.IsEnabled(self.opts.key) and not self:Blocker()
end

-- Runs fn once per frame-burst: several hooks firing in one frame paint once. Frames opened this frame get a
-- second pass a few tenths later, when the owning addon has filled them.
function Kit:Later(fn, ...)
  if not (C_Timer and C_Timer.After) then fn(...) return end
  local n = select("#", ...)
  local args = { ... }
  local key = tostring(fn)
  for i = 1, n do key = key .. tostring(args[i]) end
  if self.pending[key] then return end
  self.pending[key] = true
  C_Timer.After(0, function()
    self.pending[key] = nil
    if self:CanRun() then fn(unpack(args, 1, n)) end
  end)
end

-- Registered only when the switch is on and the target addon is loaded, so EllesmereUI's list stays clean.
function Kit:Start()
  local o = self.opts
  if not self.registered and hasEUI() and self:HasTargets() then
    self.registered = true
    self.log.registered = true
    _G.EllesmereUI.RegisterSkin(o.skinName, function(toolkit)
      self.S = toolkit
      self.log.toolkit = toolkit.apiVersion
      if o.ready then o.ready(self) end
    end)
  end
  if self.S and o.ready then o.ready(self) end
end

function Kit:Stop(what)
  self:Untrack()
  if self.watcher then self.watcher:UnregisterAllEvents() end
  if self.S then
    ns.Print(("The %s skin is off. Reload your UI (/reload) to bring back %s."):format(self.opts.label,
      what or "the original look"))
  end
end

-- Watches game events while the skin is on, calling fn after each (debounced).
function Kit:Watch(fn, ...)
  if not self.watcher then
    self.watcher = CreateFrame("Frame")
    self.watcher:SetScript("OnEvent", function() if self:CanRun() then self:Later(fn) end end)
  end
  for _, ev in ipairs({ ... }) do self.watcher:RegisterEvent(ev) end
end

-- Runs once per frame. All primitives are pcall'd: one odd frame must never stop the rest of a skin.
function Kit:Once(frame, key, fn)
  if not frame then return false end
  local seen = self.skinned[frame]
  if not seen then seen = {}; self.skinned[frame] = seen end
  if seen[key] then return false end
  seen[key] = true
  local ok, err = pcall(fn, frame)
  local log = self.log
  if log then
    log.counts[key] = (log.counts[key] or 0) + 1
    if not ok and #log < 8 then log[#log + 1] = key .. ": " .. tostring(err) end
  end
  return true
end

-- Primitives -------------------------------------------------------------------------------------------------
function Kit:Panel(f, o)
  self:Once(f, "panel", function(fr)
    local S = self.S
    local before = fr.GetBackdrop and fr:GetBackdrop()
    if o and o.shell then S.Shell(fr, o) else S.Panel(fr, o) end
    -- Addons that draw their own ornate backdrop keep it under ours unless it is taken off. If the toolkit put
    -- its own backdrop in its place, that one stays.
    if before and fr.SetBackdrop and fr:GetBackdrop() == before then fr:SetBackdrop(nil) end
  end)
end

function Kit:Button(b)
  self:Once(b, "button", function(btn)
    local S = self.S
    S.Button(btn)
    -- Gold labels (EUI's own profession buttons: Create, Create All): the toolkit and Blizzard's disabled grey are
    -- left alone.
    if self.opts and self.opts.goldLabels then return end
    S.StateButtonLabel(btn)
    -- The toolkit follows OnEnable/OnDisable; addons often call SetEnabled, SetText or set a font object again,
    -- which leaves the label gold or stuck grey. White when clickable, grey when not, re-applied on each of those.
    local lab = btn.Text or (btn.GetFontString and btn:GetFontString())
    if lab then
      local function reflect()
        if btn:IsEnabled() then lab:SetTextColor(1, 1, 1) else lab:SetTextColor(0.5, 0.5, 0.5) end
      end
      for _, m in ipairs({ "SetEnabled", "Enable", "Disable", "SetText", "SetTextToFit" }) do
        if btn[m] then hooksecurefunc(btn, m, reflect) end
      end
      if lab.SetFontObject then hooksecurefunc(lab, "SetFontObject", reflect) end
      btn:HookScript("OnShow", reflect)
      reflect()
    end
  end)
end

-- Side tab (LargeSideTabButtonTemplate), the way EUI dresses the vanilla Group Finder's three: the metal
-- background and glow faded, the selected art a light grey, and a dark rim over the selection.
function Kit:SideTab(tab, fadeBackground)
  if not tab then return end
  self:Once(tab, "sidetab", function(t)
    local st = t.SelectedTexture
    if not st then return end
    local b = t:CreateTexture(nil, "OVERLAY", nil, -1)
    b:SetAtlas("common-sidetab-hover")
    b:SetAllPoints(st)
    b:SetVertexColor(0, 0, 0)
    -- The metal background and edge stay: they give the tab its frame. Only the glow and the selection tint change.
    if fadeBackground and t.Background then t.Background:SetAlpha(0) end
    if t.TabGlow then t.TabGlow:SetVertexColor(1, 1, 1, 0) end
    st:SetVertexColor(0.90, 0.90, 0.92)
  end)
end

function Kit:Tab(t) self:Once(t, "tab", function(tab) self.S.Tab(tab) end) end
function Kit:Close(b) self:Once(b, "close", function(btn) self.S.CloseButton(btn) end) end
function Kit:EditBox(e, o) self:Once(e, "edit", function(box) self.S.EditBox(box, o) end) end
function Kit:Dropdown(d) self:Once(d, "dropdown", function(dd) self.S.Dropdown(dd) end) end

-- Scroll bar: the toolkit paints it; the arrow buttons and the thumb art of the other addon are muted on top,
-- and again whenever that addon sets them (RestedXP does, on every theme reload).
function Kit:ScrollBar(sb)
  self:Once(sb, "scroll", function(bar)
    -- EllesmereUI's scroll bar painter handles the modern bar (a Track with a Thumb). The classic bar (a slider
    -- with up and down arrow buttons, as RestedXP and older addons use) is not touched by it, so it is dressed the
    -- same way here: track art and arrows gone, the thumb a slim light strip.
    if bar.Track then self.S.ScrollBar(bar)
    elseif self.S.FadeRegions then self.S.FadeRegions(bar) end
    self:RepaintScrollBar(bar)
    if not bar.Track and bar.SetThumbTexture then
      hooksecurefunc(bar, "SetThumbTexture", function() self:RepaintScrollBar(bar) end)
    end
  end)
end

-- Re-applies what an addon puts back on a classic scroll bar (RestedXP sets arrows and knob on every theme reload).
function Kit:RepaintScrollBar(bar)
  if not bar then return end
  for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton", "scrollUpButton", "scrollDownButton" }) do
    local arrow = bar[key]
    if arrow then
      for _, part in ipairs({ "Normal", "Pushed", "Disabled", "Highlight" }) do mute(arrow[part]) end
      muteStates(arrow)
    end
  end
  if not bar.Track and bar.GetThumbTexture then
    local thumb = bar:GetThumbTexture()
    if thumb then
      -- The house thumb: a 4px strip, white at 30%.
      pcall(thumb.SetColorTexture, thumb, 1, 1, 1, 0.3)
      pcall(thumb.SetSize, thumb, 4, 40)
    end
  end
end

-- Check box: the toolkit draws the box and the accent check; the addon's own box and check art is muted and
-- kept muted when it sets them again.
function Kit:Checkbox(cb, o)
  o = o or self.opts.checkOpts
  self:Once(cb, "check", function(box)
    self.S.Checkbox(box, o)
    local function tidy()
      local normal = box.GetNormalTexture and box:GetNormalTexture()
      if normal then mute(normal) end
      local pushed = box.GetPushedTexture and box:GetPushedTexture()
      if pushed then mute(pushed) end
      local checked = box.GetCheckedTexture and box:GetCheckedTexture()
      -- Only when asked (o.accentCheck): the toolkit paints its own accent check, and tinting Blizzard's gold
      -- check texture instead gives a muddy gold rather than EUI's tan check.
      if checked and o and o.accentCheck then
        local r, g, b = self.S.GetAccentColor()
        checked:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        checked:SetVertexColor(r, g, b, 1)
        checked:SetAlpha(1)
      end
    end
    tidy()
    for _, m in ipairs({ "SetNormalTexture", "SetCheckedTexture", "SetDisabledCheckedTexture", "SetPushedTexture" }) do
      if box[m] then hooksecurefunc(box, m, tidy) end
    end
  end)
end

-- Slider: a thin light track and a small bar for the thumb, drawn here because the toolkit has no slider.
function Kit:Slider(sl)
  self:Once(sl, "slider", function(s)
    if s.SetBackdrop then s:SetBackdrop(nil) end
    local ar, ag, ab = self.S.GetAccentColor()
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetColorTexture(1, 1, 1, 0.14)
    if s:GetOrientation() == "VERTICAL" then
      track:SetWidth(2); track:SetPoint("TOP"); track:SetPoint("BOTTOM")
    else
      track:SetHeight(2); track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    end
    local thumb = s:GetThumbTexture()
    if thumb then
      thumb:SetColorTexture(ar, ag, ab, 1)
      if s:GetOrientation() == "VERTICAL" then thumb:SetSize(10, 6) else thumb:SetSize(6, 12) end
    end
  end)
end

-- A small drawn glyph on a flat button (menu lines, resize corner): no round art, no asset of the other addon.
local GLYPHS = {
  menu = { { 0, 4, 10, 1 }, { 0, 0, 10, 1 }, { 0, -4, 10, 1 } },
  grip = { { -4, -4, 2, 2 }, { 0, -4, 2, 2 }, { 4, -4, 2, 2 }, { 0, 0, 2, 2 }, { 4, 0, 2, 2 }, { 4, 4, 2, 2 } },
}
function Kit:Glyph(btn, kind, flat)
  self:Once(btn, "glyph", function(b)
    muteStates(b)
    if flat ~= false then pcall(self.S.Button, b) end
    local tex = {}
    for i, g in ipairs(GLYPHS[kind]) do
      local t = b:CreateTexture(nil, "OVERLAY")
      t:SetColorTexture(1, 1, 1, 0.7)
      t:SetSize(g[3], g[4])
      t:SetPoint("CENTER", b, "CENTER", g[1], g[2])
      tex[i] = t
    end
    b:HookScript("OnEnter", function()
      local r, g, bl = self.S.GetAccentColor()
      for _, t in ipairs(tex) do t:SetColorTexture(r, g, bl, 1) end
    end)
    b:HookScript("OnLeave", function() for _, t in ipairs(tex) do t:SetColorTexture(1, 1, 1, 0.7) end end)
  end)
end

-- An EllesmereUI icon on a flat button: the icon is drawn from EllesmereUI's own media folder (white, tinted with
-- the accent on hover). path is looked up by the caller from EllesmereUI's public constants; with none, the drawn
-- glyph is used instead.
function Kit:Icon(btn, path, size, fallbackGlyph, flat)
  if not path then return self:Glyph(btn, fallbackGlyph, flat) end
  self:Once(btn, "glyph", function(b)
    muteStates(b)
    if flat ~= false then pcall(self.S.Button, b) end
    local t = b:CreateTexture(nil, "OVERLAY")
    t:SetTexture(path)
    t:SetSize(size or 14, size or 14)
    t:SetPoint("CENTER")
    t:SetVertexColor(1, 1, 1, 0.75)
    b:HookScript("OnEnter", function()
      local r, g, bl = self.S.GetAccentColor()
      t:SetVertexColor(r, g, bl, 1)
    end)
    b:HookScript("OnLeave", function() t:SetVertexColor(1, 1, 1, 0.75) end)
  end)
end

-- Item slot: EllesmereUI's house slot where it has one, a squared icon with a border otherwise.
function Kit:ItemSlot(btn, iconTexture)
  self:Once(btn, "item", function(b)
    local S = self.S
    if S.ItemButton then S.ItemButton(b, iconTexture and { icon = iconTexture } or nil)
    elseif iconTexture then S.SquareIcon(iconTexture, b, true) end
  end)
end

-- The sweep -------------------------------------------------------------------------------------------------
local function name(f) return (f.GetName and f:GetName() or ""):lower() end

local function isRed(b)
  if b.Left and b.Middle and b.Right then return true end
  local art = stateArt(b)
  return (art:find("panel%-button") or art:find("redbutton")) ~= nil
end

local function isClose(b)
  local n = name(b)
  if n:find("closebutton$") or n:find("close$") or b.CloseButton == b then return true end
  local art = stateArt(b)
  return art:find("minimizebutton") ~= nil or art:find("redbutton%-exit") ~= nil
end

local function isTab(b)
  if b.LeftDisabled or b.leftDisabled or b.Left and b.Right and name(b):find("tab%d*$") then return true end
  return name(b):find("tab%d+$") ~= nil and b.Left ~= nil
end

local function isScrollBar(f)
  return f.ScrollUpButton or f.ScrollDownButton or f.scrollUpButton or f.scrollDownButton
    or (f:IsObjectType("Slider") and f:GetOrientation() == "VERTICAL" and name(f):find("scrollbar") ~= nil)
end

-- An addon's ornate, gold-or-stone edge. Flat one-pixel edges are the addon's own state colours and stay.
local function ornate(f)
  if not (f.GetBackdrop and f.SetBackdrop) then return false end
  local ok, bd = pcall(f.GetBackdrop, f)
  if not (ok and type(bd) == "table") then return false end
  local edge = type(bd.edgeFile) == "string" and bd.edgeFile:lower() or ""
  local bg = type(bd.bgFile) == "string" and bd.bgFile:lower() or ""
  return edge:find("tooltip") or edge:find("dialog") or edge:find("border") or edge:find("rxp")
    or bg:find("rock") or bg:find("dialogbox") or false
end

-- Paints one child by what it is. Returns true when it was something we know.
function Kit:Child(c)
  local kind = c.GetObjectType and c:GetObjectType()
  -- Drop-downs first: on some clients a DropdownButton reports "Button" as its object type.
  if kind == "DropdownButton" or (c.GenerateMenu and c.SetupMenu) then
    self:Dropdown(c)
  elseif kind == "Button" then
    if isTab(c) then self:Tab(c)
    elseif isClose(c) then self:Close(c)
    elseif isRed(c) then self:Button(c)
    elseif ornate(c) then self:Panel(c, { inset = true })
    else return false end
  elseif kind == "CheckButton" then
    self:Checkbox(c)
  elseif kind == "EditBox" then
    -- Only template boxes carry the three art pieces; a plain flat one is the addon's own style.
    if c.Left or c.Middle or c.Right or ornate(c) then self:EditBox(c) end
  elseif kind == "Slider" then
    if isScrollBar(c) then self:ScrollBar(c) else self:Slider(c) end
  elseif isScrollBar(c) then
    self:ScrollBar(c)
  elseif ornate(c) then
    self:Panel(c, { inset = true })
  else
    return false
  end
  return true
end

-- Walks a frame and paints everything inside it. Depth and size are capped so a long pooled list stays cheap, and
-- a frame already painted costs one table lookup.
function Kit:Scan(root, depth, budget)
  if not root or not self.S then return end
  depth = depth or 0
  -- Big windows (LFG Forever's filter column is a scroll child inside sections inside rows) nest deeper than ten
  -- levels, so the depth cap is generous and a node budget keeps one pass cheap.
  budget = budget or { n = 0 }
  if depth > 24 or budget.n > 4000 then return end
  local children = { root:GetChildren() }
  for i = 1, math.min(#children, 400) do
    local c = children[i]
    budget.n = budget.n + 1
    -- Side tabs (LargeSideTabButtonTemplate) keep their own art: nothing in or on them is touched here.
    local sideTab = rawget(c, "SelectedTexture") and rawget(c, "Icon") and c.SetCustomOnMouseUpHandler
    if not sideTab then
      pcall(self.Child, self, c)
      self:Scan(c, depth + 1, budget)
    end
  end
end

-- A whole window of another addon: the shell (or flat panel), its close button and everything inside.
function Kit:Window(frame, o)
  if not frame then return end
  self:Panel(frame, { shell = true, noTopBar = not (o and o.topBar), noBorder = o and o.noBorder })
  self:Scan(frame, 0)
end

-- Windows an addon builds late (when first opened, or again after a language change): a once-a-second check for
-- each named frame while the skin is on. A frame found gets painted, and painted again whenever it is shown.
-- roots: list of { name = "GlobalFrameName", paint = function(kit, frame) }
function Kit:Track(roots)
  if self.ticker or not (C_Timer and C_Timer.NewTicker) then return end
  local hookedFrames = setmetatable({}, { __mode = "k" })
  local function paintLogged(r, f)
    local ok, err = pcall(r.paint, self, f)
    self.log.paints = (self.log.paints or 0) + 1
    if not ok and #self.log < 8 then self.log[#self.log + 1] = r.name .. " paint: " .. tostring(err) end
  end
  local function check()
    self.log.canRun = self:CanRun() and true or false
    self.log.blocker = self:Blocker()
    if not self:CanRun() then return end
    for _, r in ipairs(roots) do
      local f = _G[r.name]
      self.log["found_" .. r.name] = f ~= nil
      if f and not hookedFrames[f] then
        hookedFrames[f] = true
        f:HookScript("OnShow", function()
          -- Painted before the window first draws (no visible switch-over), and again once it has settled.
          if self:CanRun() then paintLogged(r, f); C_Timer.After(0.4, function() if self:CanRun() then paintLogged(r, f) end end) end
        end)
        paintLogged(r, f)
      end
    end
  end
  -- Looks for each window a tenth of a second apart until all are found (so a window an addon builds on first
  -- open is painted at once), then once a second for rebuilds.
  local found = 0
  local function checkFast(t)
    check()
    found = 0
    for _, r in ipairs(roots) do if _G[r.name] then found = found + 1 end end
    if found >= #roots and self.ticker == t then
      t:Cancel()
      self.ticker = C_Timer.NewTicker(1, check)
    end
  end
  check()
  self.ticker = C_Timer.NewTicker(0.1, checkFast)
end

function Kit:Untrack()
  if self.ticker then self.ticker:Cancel(); self.ticker = nil end
end
