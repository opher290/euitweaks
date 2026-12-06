if EUI_CLIENT_BLOCKED then return end
-- Mount Logic (WoW Forever only). One key summons a random mount, or dismounts you when mounted.
-- Favourites (when you have any) narrow the pick; with none, any usable mount can be picked.
-- Off until turned on AND a key is bound: the button, binding and hooks are created lazily.
-- Carrot on a Stick is its own module ("carrot"); this module's settings menu only shows its toggles.
local ADDON, ns = ...
if not (EllesmereUI and EllesmereUI.IS_FOREVER) then return end

local BUTTON_NAME = "EUINutsMountButton"
local button, wasMounted, sitHooked
local function L(s) return (EllesmereUI.L and EllesmereUI.L(s)) or s end

local mod = ns.RegisterModule("mountLogic", {
    name = "Mount Logic",
    defaults = {
        key = false,         -- the binding chord, false = unbound
        pool = "auto",       -- "auto" favourites else any, "favsOnly", "any"
        favsOwn = false,     -- favourites per character instead of account-wide
        sitDismount = false, -- /sit while mounted dismounts first
        announce = true,
    },
})

local function Say(msg)
    if ns.Config("carrot").announce then ns.Print(msg) end
end

-- Favourites ---------------------------------------------------------------------------------------------
-- Account-wide list: EllesmereUIDB.mountFavs[mountID] = true (what the Mounts-tab stars read). With
-- "favourites per character" on, this character's own list lives in EUINutsAndBoltsDB.mountFavsChars.
local function charKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

function ns.MountFavs(create)
    if ns.Config("mountLogic").favsOwn then
        local db = EUINutsAndBoltsDB
        if not db then return nil end
        if create then
            db.mountFavsChars = db.mountFavsChars or {}
            db.mountFavsChars[charKey()] = db.mountFavsChars[charKey()] or {}
        end
        return db.mountFavsChars and db.mountFavsChars[charKey()]
    end
    if create then
        if not EllesmereUIDB then EllesmereUIDB = {} end
        EllesmereUIDB.mountFavs = EllesmereUIDB.mountFavs or {}
    end
    return EllesmereUIDB and EllesmereUIDB.mountFavs
end

function ns.MountFavChanged()
    local stars = ns.modules.mountStars
    if stars and stars.active and stars.Refresh then stars.Refresh() end
end

local function PickMount()
    local favs = ns.MountFavs(false)
    local pool = ns.Config("mountLogic").pool
    local all, fav = {}, {}
    for _, id in ipairs(C_MountJournal.GetMountIDs()) do
        local _, _, _, _, isUsable, _, _, _, _, hidden, collected = C_MountJournal.GetMountInfoByID(id)
        if collected and isUsable and not hidden then
            all[#all + 1] = id
            if favs and favs[id] then fav[#fav + 1] = id end
        end
    end
    local list
    if pool == "any" then list = all
    elseif pool == "favsOnly" then list = fav
    else list = (#fav > 0) and fav or all end
    if #list == 0 then return nil end
    return list[math.random(#list)]
end

-- The key ------------------------------------------------------------------------------------------------
local function BuildButton()
    if button then return end
    button = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("type", "macro")
    button:SetAttribute("macrotext", "/dismount [mounted]") -- the secure half; summoning is below
    button:Hide()
    button:SetScript("PreClick", function() wasMounted = IsMounted() and true or false end)
    button:SetScript("PostClick", function()
        -- C_MountJournal.SummonByID is protected, so it runs here, after the click, on the hardware event.
        if wasMounted or InCombatLockdown() then return end
        local id = PickMount()
        if id then
            C_MountJournal.SummonByID(id)
        elseif ns.Config("mountLogic").pool == "favsOnly" then
            Say("No usable favourite mount. Choose favourites in the Mount Logic menu.")
        else
            Say("No usable mount to summon.")
        end
    end)
end

local function BindKey()
    if not button then return end
    if InCombatLockdown() then
        EllesmereUI.CombatQueue.Defer("NBMountBind", BindKey)
        return
    end
    ClearOverrideBindings(button)
    local key = ns.IsEnabled("mountLogic") and ns.Config("mountLogic").key
    if key then
        button:SetAttribute("useOnKeyDown", key:find("MOUSEWHEEL") and true or false)
        SetOverrideBindingClick(button, true, key, BUTTON_NAME)
    end
end

-- A macro for the action bars; it clicks the same button as the key.
function ns.MountPickupMacro()
    if InCombatLockdown() then return end
    BuildButton()
    local name = "EUI Mount"
    local index = GetMacroIndexByName(name)
    if index == 0 then
        local ok, made = pcall(CreateMacro, name, 134400, "/click " .. BUTTON_NAME)
        if not ok or not made then
            Say("Could not create the macro (the macro list may be full).")
            return
        end
        index = made
    end
    PickupMacro(index)
end

local sitDebug = false
function ns.MountSitDebug(on) sitDebug = on and true or false end

local function TrySitDismount(via)
    if sitDebug then ns.Print("sit seen via " .. via) end
    local c = ns.Config("mountLogic")
    if not (ns.IsEnabled("mountLogic") and c.key and c.sitDismount) then return end
    if InCombatLockdown() or not IsMounted() then return end
    Dismount()
end

local function IsSitText(text)
    if type(text) ~= "string" then return false end
    local cmd = text:match("^%s*/(%a+)")
    return cmd ~= nil and cmd:lower() == "sit"
end

-- /sit can arrive through three doors, depending on how it was typed: the emote function, the chat box, or a
-- macro line. All three are watched; whichever fires first dismounts (a second call is harmless).
local function InstallSitHook()
    if sitHooked then return end
    sitHooked = true
    if type(DoEmote) == "function" then
        hooksecurefunc("DoEmote", function(token)
            if type(token) == "string" and token:upper() == "SIT" then TrySitDismount("DoEmote") end
        end)
    end
    if type(ChatEdit_ParseText) == "function" then
        hooksecurefunc("ChatEdit_ParseText", function(editBox)
            if editBox and editBox.GetText and IsSitText(editBox:GetText()) then TrySitDismount("chat box") end
        end)
    end
    if type(ChatEdit_SendText) == "function" then
        hooksecurefunc("ChatEdit_SendText", function(editBox)
            if editBox and editBox.GetText and IsSitText(editBox:GetText()) then TrySitDismount("chat send") end
        end)
    end
    if type(RunMacroText) == "function" then
        hooksecurefunc("RunMacroText", function(text)
            if type(text) == "string" then
                for line in text:gmatch("[^\r\n]+") do
                    if IsSitText(line) then TrySitDismount("macro") break end
                end
            end
        end)
    end
end

-- Called by the options after any change (and on enable/disable).
function mod.Apply()
    local c = ns.Config("mountLogic")
    local on = ns.IsEnabled("mountLogic") and c.key
    if on then BuildButton() end
    if on and c.sitDismount then InstallSitHook() end
    BindKey()
end

function mod:OnEnable() mod.Apply() end
function mod:OnDisable() BindKey() end

-- Favourite Mounts popup (a searchable checklist; changes apply as you click) -----------------------------
local mountFavPopup

local function MountFavCount()
    local n = 0
    for _ in pairs(ns.MountFavs(false) or {}) do n = n + 1 end
    return n
end

function ns.ShowMountFavoritesPopup()
    if not mountFavPopup then
        local FONT = EllesmereUI._font or "Interface\\AddOns\\EllesmereUI\\media\\fonts\\EUI Highway.ttf"
        local EG = EllesmereUI.ELLESMERE_GREEN or { r = 0.05, g = 0.82, b = 0.62 }
        local POPUP_W, POPUP_H, ROW_H = 420, 560, 28
        local ppScale = EllesmereUI.GetPopupScale() or 1

        local dimmer = CreateFrame("Frame", nil, UIParent)
        dimmer:SetFrameStrata("FULLSCREEN_DIALOG")
        dimmer:SetAllPoints(UIParent)
        dimmer:EnableMouse(true)
        dimmer:EnableMouseWheel(true)
        dimmer:SetScript("OnMouseWheel", function() end)
        dimmer:Hide()
        dimmer:SetScale(ppScale)
        local dimTex = dimmer:CreateTexture(nil, "BACKGROUND")
        dimTex:SetAllPoints()
        dimTex:SetColorTexture(0, 0, 0, 0.25)

        local popup = CreateFrame("Frame", nil, dimmer)
        popup:SetScale(EllesmereUI.PopupBump(1))
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetFrameLevel(dimmer:GetFrameLevel() + 10)
        popup:SetSize(POPUP_W, POPUP_H)
        popup:SetPoint("CENTER", EllesmereUI._mainFrame or UIParent, "CENTER", 0, 0)
        popup:EnableMouse(true)
        local pf = EllesmereUI._popupFrames
        if pf then pf[#pf + 1] = { popup = popup, dimmer = dimmer } end

        local bg = popup:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.077, 0.068, 0.058, 1)
        EllesmereUI.MakeRoundedBorder(popup, 1, 1, 1, 0.15, bg)

        local title = popup:CreateFontString(nil, "OVERLAY")
        title:SetFont(FONT, 22, "")
        title:SetTextColor(1, 1, 1, 1)
        title:SetPoint("TOP", popup, "TOP", 0, -24)
        title:SetText(L("Favorite Mounts"))

        local count = popup:CreateFontString(nil, "OVERLAY")
        count:SetFont(FONT, 14, "")
        count:SetTextColor(1, 1, 1, 0.45)
        count:SetPoint("TOP", title, "BOTTOM", 0, -6)

        -- Search box
        local search = CreateFrame("EditBox", nil, popup)
        search:SetSize(POPUP_W - 60, 26)
        search:SetPoint("TOP", popup, "TOP", 0, -84)
        search:SetAutoFocus(false)
        search:SetFont(FONT, 14, "")
        search:SetTextInsets(8, 8, 0, 0)
        local sbg = search:CreateTexture(nil, "BACKGROUND")
        sbg:SetAllPoints()
        sbg:SetColorTexture(0.114, 0.106, 0.099, 1)
        EllesmereUI.MakeRoundedBorder(search, 1, 1, 1, 0.15, sbg)
        search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

        -- Scrolling list
        local scroll = CreateFrame("ScrollFrame", nil, popup)
        scroll:SetPoint("TOPLEFT", popup, "TOPLEFT", 30, -120)
        scroll:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -30, 96)
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(POPUP_W - 60, 10)
        scroll:SetScrollChild(content)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local max = math.max(0, content:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * ROW_H * 3)))
        end)

        local rows = {}
        local function Refresh()
            local filter = (search:GetText() or ""):lower()
            local favs = ns.MountFavs(false) or {}
            local y = 0
            for _, row in ipairs(rows) do
                if filter == "" or row._name:lower():find(filter, 1, true) then
                    row:ClearAllPoints()
                    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    row:Show()
                    y = y + ROW_H
                    if favs[row._id] then
                        row._check:Show(); row._boxBorder:SetColor(EG.r, EG.g, EG.b, 0.8)
                    else
                        row._check:Hide(); row._boxBorder:SetColor(0.4, 0.4, 0.4, 0.6)
                    end
                else
                    row:Hide()
                end
            end
            content:SetHeight(math.max(10, y))
            count:SetText(MountFavCount() .. " " .. L("chosen"))
        end
        popup._refresh = Refresh
        search:SetScript("OnTextChanged", Refresh)

        -- One row per collected mount, built once when the popup first opens.
        local function BuildRows()
            local list = {}
            for _, id in ipairs(C_MountJournal.GetMountIDs()) do
                local name, _, icon, _, _, _, _, _, _, hidden, collected = C_MountJournal.GetMountInfoByID(id)
                if collected and not hidden and name then list[#list + 1] = { id = id, name = name, icon = icon } end
            end
            table.sort(list, function(a, b) return a.name < b.name end)
            for _, m in ipairs(list) do
                local row = CreateFrame("Button", nil, content)
                row:SetSize(POPUP_W - 60, ROW_H)
                row._id, row._name = m.id, m.name
                local box = CreateFrame("Frame", nil, row)
                box:SetSize(18, 18)
                box:SetPoint("LEFT", row, "LEFT", 4, 0)
                local boxBg = box:CreateTexture(nil, "BACKGROUND")
                boxBg:SetAllPoints()
                boxBg:SetColorTexture(0.114, 0.106, 0.099, 1)
                row._boxBorder = EllesmereUI.MakeRoundedBorder(box, 0.4, 0.4, 0.4, 0.6, boxBg)
                local check = box:CreateTexture(nil, "ARTWORK")
                check:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3)
                check:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
                check:SetColorTexture(EG.r, EG.g, EG.b, 1)
                EllesmereUI.RoundBody(box, check, 1)
                row._check = check
                local ic = row:CreateTexture(nil, "ARTWORK")
                ic:SetSize(22, 22)
                ic:SetPoint("LEFT", box, "RIGHT", 8, 0)
                ic:SetTexture(m.icon)
                local lbl = row:CreateFontString(nil, "OVERLAY")
                lbl:SetFont(FONT, 13, "")
                lbl:SetPoint("LEFT", ic, "RIGHT", 8, 0)
                lbl:SetPoint("RIGHT", row, "RIGHT", -2, 0)
                lbl:SetJustifyH("LEFT")
                lbl:SetWordWrap(false)
                lbl:SetTextColor(1, 1, 1, 0.75)
                lbl:SetText(m.name)
                row:SetScript("OnEnter", function() lbl:SetTextColor(1, 1, 1, 1) end)
                row:SetScript("OnLeave", function() lbl:SetTextColor(1, 1, 1, 0.75) end)
                row:SetScript("OnClick", function()
                    local t = ns.MountFavs(true)
                    if not t then return end
                    if t[m.id] then t[m.id] = nil else t[m.id] = true end
                    Refresh()
                    ns.MountFavChanged()
                end)
                rows[#rows + 1] = row
            end
        end
        popup._build = BuildRows

        -- Clear link
        local clearBtn = CreateFrame("Button", nil, popup)
        local clearLbl = clearBtn:CreateFontString(nil, "OVERLAY")
        clearLbl:SetFont(FONT, 14, "")
        clearLbl:SetText(L("Clear All"))
        clearLbl:SetTextColor(1, 1, 1, 0.45)
        clearLbl:SetPoint("CENTER")
        clearBtn:SetSize(clearLbl:GetStringWidth() + 4, 20)
        clearBtn:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 30, 66)
        clearBtn:SetScript("OnEnter", function() clearLbl:SetTextColor(1, 1, 1, 0.8) end)
        clearBtn:SetScript("OnLeave", function() clearLbl:SetTextColor(1, 1, 1, 0.45) end)
        clearBtn:SetScript("OnClick", function()
            local t = ns.MountFavs(false)
            if t then wipe(t) end
            Refresh()
            ns.MountFavChanged()
        end)

        -- Action bar button: drag it onto a bar (or click to pick it up).
        local drag = CreateFrame("Button", nil, popup)
        drag:SetSize(32, 32)
        drag:SetPoint("BOTTOMLEFT", popup, "BOTTOMLEFT", 30, 24)
        local dIcon = drag:CreateTexture(nil, "ARTWORK")
        dIcon:SetAllPoints()
        dIcon:SetTexture(134400)
        drag:RegisterForDrag("LeftButton")
        local function Pickup()
            if InCombatLockdown() then return end
            ns.MountPickupMacro()
        end
        drag:SetScript("OnDragStart", Pickup)
        drag:SetScript("OnClick", Pickup)
        drag:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L("Mount Button"))
            GameTooltip:AddLine(L("Drag onto an action bar to summon or dismount a mount from the bar."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        drag:SetScript("OnLeave", function() GameTooltip:Hide() end)
        local dLbl = popup:CreateFontString(nil, "OVERLAY")
        dLbl:SetFont(FONT, 13, "")
        dLbl:SetTextColor(1, 1, 1, 0.55)
        dLbl:SetPoint("LEFT", drag, "RIGHT", 10, 0)
        dLbl:SetText(L("Drag to an action bar"))

        -- Done button
        local doneBtn = CreateFrame("Button", nil, popup)
        doneBtn:SetSize(110, 32)
        doneBtn:SetPoint("BOTTOMRIGHT", popup, "BOTTOMRIGHT", -30, 24)
        local doneBg = doneBtn:CreateTexture(nil, "BACKGROUND")
        doneBg:SetAllPoints()
        doneBg:SetColorTexture(0.077, 0.068, 0.058, 0.92)
        EllesmereUI.MakeRoundedBorder(doneBtn, EG.r, EG.g, EG.b, 0.9, doneBg)
        local doneLbl = doneBtn:CreateFontString(nil, "OVERLAY")
        doneLbl:SetFont(FONT, 15, "")
        doneLbl:SetPoint("CENTER")
        doneLbl:SetText(L("Done"))
        doneLbl:SetTextColor(EG.r, EG.g, EG.b, 0.9)
        doneBtn:SetScript("OnClick", function() dimmer:Hide() end)

        dimmer:SetScript("OnMouseDown", function(self)
            if not popup:IsMouseOver() then self:Hide() end
        end)
        EllesmereUI.PopupTakeKeys(popup, dimmer)
        popup:SetScript("OnKeyDown", function(self, key)
            if InCombatLockdown() then return end
            if key == "ESCAPE" then
                self:SetPropagateKeyboardInput(false)
                dimmer:Hide()
            else
                self:SetPropagateKeyboardInput(true)
            end
        end)

        popup._dimmer = dimmer
        mountFavPopup = popup
    end

    if not mountFavPopup._built then
        mountFavPopup._built = true
        mountFavPopup._build()
    end
    mountFavPopup._refresh()
    mountFavPopup._dimmer:Show()
end
