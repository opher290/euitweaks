if EUI_CLIENT_BLOCKED then return end
-- Mounts tab favourite stars: one star on every row and on the preview panel of the Mounts tab. Click toggles the
-- mount in a favourites list kept in EllesmereUIDB.mountFavs[mountID] = true (nil when empty), account-wide, so
-- nothing else is needed for it to work. The Mounts frame has no global name in Forever, so it is found by walking
-- frames for the debug name.
local ADDON, ns = ...

local mod = ns.RegisterModule("mountStars", { name = "Mount favourite stars" })
local journal, ticker, watcher
local STAR_ATLAS = "auctionhouse-icon-favorite"

local function favs(create)
    local db = _G.EllesmereUIDB
    if not db then return nil end
    if not db.mountFavs and create then db.mountFavs = {} end
    return db.mountFavs
end

local function accent()
    local E = _G.EllesmereUI
    if E and E.GetAccentColor then
        local ok, r, g, b = pcall(E.GetAccentColor)
        if ok and r then return r, g, b end
    end
    return 1, 0.82, 0
end

local function idFromData(data)
    if type(data) == "table" then
        if data.mountID then return data.mountID end
        data = data.index
    end
    if type(data) == "number" and C_MountJournal.GetDisplayedMountInfo then
        local _, _, _, _, _, _, _, _, _, _, _, id = C_MountJournal.GetDisplayedMountInfo(data)
        return id
    end
end

local function mountIDOf(row)
    if row.mountID then return row.mountID end
    local data = row.GetElementData and row:GetElementData()
    if type(data) == "table" and data.mountID then return data.mountID end
    local idx = type(data) == "number" and data or row.index
    if idx and C_MountJournal.GetDisplayedMountInfo then
        local _, _, _, _, _, _, _, _, _, _, _, id = C_MountJournal.GetDisplayedMountInfo(idx)
        return id
    end
end

local function paint(star)
    local on = star.mountID and favs() and favs()[star.mountID]
    local r, g, b = accent()
    star.tex:SetDesaturated(not on)
    if on then star.tex:SetVertexColor(r, g, b) else star.tex:SetVertexColor(0.55, 0.55, 0.55) end
    star.tex:SetAlpha(on and 1 or (star.hover and 0.9 or 0.45))
end

local function toggle(star)
    local id = star.mountID
    if not id then return end
    local t = favs(true)
    if not t then return end
    if t[id] then t[id] = nil else t[id] = true end
    if next(t) == nil then _G.EllesmereUIDB.mountFavs = nil end
    local E = _G.EllesmereUI
    if E and E._mountFavChanged then E._mountFavChanged() end
    mod.Refresh()
end

local function ensureStar(row)
    local star = row.EUINutsStar
    if not star then
        star = CreateFrame("Button", nil, row)
        star:SetSize(16, 16)
        star:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        star:SetFrameLevel(row:GetFrameLevel() + 5)
        star.tex = star:CreateTexture(nil, "OVERLAY")
        star.tex:SetAllPoints()
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(STAR_ATLAS) then
            star.tex:SetAtlas(STAR_ATLAS)
        else
            star.tex:SetTexture("Interface\\Common\\ReputationStar")
            star.tex:SetTexCoord(0, 0.5, 0, 0.5)
        end
        star:SetScript("OnClick", toggle)
        star:SetScript("OnEnter", function(s)
            s.hover = true; paint(s)
            GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
            local on = s.mountID and favs() and favs()[s.mountID]
            GameTooltip:SetText(on and "Remove from favourites" or "Add to favourites")
            GameTooltip:Show()
        end)
        star:SetScript("OnLeave", function(s) s.hover = false; paint(s); GameTooltip:Hide() end)
        row.EUINutsStar = star
    end
    star.mountID = mountIDOf(row)
    star:SetShown(star.mountID ~= nil)
    paint(star)
end


-- Preview panel star: sits on the selected mount's name line in the right-hand display.
local function previewStar()
    local d = journal and journal.MountDisplay
    if not d then return end
    local anchor = d.InfoButton or d
    local star = d.EUINutsStar
    if not star then
        star = CreateFrame("Button", nil, d)
        star:SetSize(20, 20)
        local nm = anchor.Name
        if nm and nm.GetStringWidth then star:SetPoint("LEFT", nm, "LEFT", 0, 0); star.afterName = nm
        else star:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", -8, -8) end
        star:SetFrameLevel(d:GetFrameLevel() + 20)
        star.tex = star:CreateTexture(nil, "OVERLAY")
        star.tex:SetAllPoints()
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(STAR_ATLAS) then
            star.tex:SetAtlas(STAR_ATLAS)
        else
            star.tex:SetTexture("Interface\\Common\\ReputationStar")
            star.tex:SetTexCoord(0, 0.5, 0, 0.5)
        end
        star:SetScript("OnClick", toggle)
        star:SetScript("OnEnter", function(s2) s2.hover = true; paint(s2) end)
        star:SetScript("OnLeave", function(s2) s2.hover = false; paint(s2) end)
        d.EUINutsStar = star
    end
    if star.afterName then
        star:ClearAllPoints()
        local w = star.afterName:GetStringWidth() or 0
        star:SetPoint("LEFT", star.afterName, "LEFT", w + 10, 0)
    end
    star.mountID = journal.selectedMountID
    star:SetShown(star.mountID ~= nil)
    paint(star)
end

function mod.Refresh()
    if not journal or not journal.ScrollBox or not journal:IsShown() then return end
    journal.ScrollBox:ForEachFrame(ensureStar)
    previewStar()
end

local function find()
    local f = EnumerateFrames()
    while f do
        -- Cheap structural test first; debug names of some frames are secret values and must not be compared.
        if not (f.IsForbidden and f:IsForbidden()) and rawget(f, "ScrollBox") and rawget(f, "LeftInset") then
            local ok, name = pcall(f.GetDebugName, f)
            if ok and not (issecretvalue and issecretvalue(name)) and name == "MountJournal" then return f end
        end
        f = EnumerateFrames(f)
    end
end

local function attach(f)
    journal = f
    local function start()
        if ticker then ticker:Cancel() end
        ticker = C_Timer.NewTicker(0.25, mod.Refresh)
        mod.Refresh()
    end
    local function stop() if ticker then ticker:Cancel(); ticker = nil end end
    journal:HookScript("OnShow", function() if ns.IsEnabled("mountStars") then start() end end)
    journal:HookScript("OnHide", stop)
    if journal:IsShown() then start() end
    mod.attached = true
end

function mod:OnEnable()
    if mod.attached then mod.Refresh(); return end
    if watcher then return end
    local tries = 0
    watcher = C_Timer.NewTicker(1, function(t)
        tries = tries + 1
        local f = find()
        if f then t:Cancel(); watcher = nil; attach(f)
        elseif tries > 600 then t:Cancel(); watcher = nil end
    end)
end

function mod:OnDisable()
    if journal then
        if journal.MountDisplay and journal.MountDisplay.EUINutsStar then journal.MountDisplay.EUINutsStar:Hide() end
    end
    if ticker then ticker:Cancel(); ticker = nil end
    if journal and journal.ScrollBox then
        journal.ScrollBox:ForEachFrame(function(r) if r.EUINutsStar then r.EUINutsStar:Hide() end end)
    end
end
