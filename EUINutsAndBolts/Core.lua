if EUI_CLIENT_BLOCKED then return end
-- EUI Nuts & Bolts: core. A small module registry with zero cost while a module is off:
-- a module registers its events only while enabled, and its Install() runs on first enable.
local ADDON, ns = ...
_G.EUINutsAndBolts = ns

ns.modules = {}
ns.moduleOrder = {}

local frame = CreateFrame("Frame")
local wanted = {}

local function db()
    if not EUINutsAndBoltsDB then EUINutsAndBoltsDB = {} end
    return EUINutsAndBoltsDB
end

-- Per-module settings table, filled with the module's defaults (all OFF unless a default says otherwise).
function ns.Config(key)
    local d = db()
    local cfg = d[key]
    if not cfg then cfg = {}; d[key] = cfg end
    local mod = ns.modules[key]
    if mod then
        for k, v in pairs(mod.defaults) do
            if cfg[k] == nil then cfg[k] = v end
        end
    end
    return cfg
end

function ns.Print(msg)
    print("|cff0cd29fNuts & Bolts:|r " .. tostring(msg))
end

function ns.RegisterModule(key, def)
    def.key = key
    def.defaults = def.defaults or {}
    def.defaults.enabled = def.defaults.enabled or false
    ns.modules[key] = def
    ns.moduleOrder[#ns.moduleOrder + 1] = key
    return def
end

local function activate(mod)
    if mod.active then return end
    mod.active = true
    if mod.Install and not mod.installed then
        mod.installed = true
        mod:Install()
    end
    for event in pairs(mod.events or {}) do
        local list = wanted[event]
        if not list then
            list = {}
            wanted[event] = list
            pcall(frame.RegisterEvent, frame, event)
        end
        list[#list + 1] = mod
    end
    if mod.OnEnable then mod:OnEnable() end
end

local function deactivate(mod)
    if not mod.active then return end
    mod.active = false
    if mod.OnDisable then mod:OnDisable() end
    for event in pairs(mod.events or {}) do
        local list = wanted[event]
        if list then
            for i = #list, 1, -1 do
                if list[i] == mod then table.remove(list, i) end
            end
            if #list == 0 then
                wanted[event] = nil
                frame:UnregisterEvent(event)
            end
        end
    end
end

function ns.IsEnabled(key)
    return ns.Config(key).enabled == true
end

function ns.SetEnabled(key, on)
    local mod = ns.modules[key]
    if not mod then return end
    ns.Config(key).enabled = on and true or false
    if on then activate(mod) else deactivate(mod) end
end

frame:SetScript("OnEvent", function(_, event, ...)
    local list = wanted[event]
    if not list then return end
    for i = 1, #list do
        local mod = list[i]
        local fn = mod.events[event]
        if fn then fn(mod, event, ...) end
    end
end)

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    for _, key in ipairs(ns.moduleOrder) do
        if ns.IsEnabled(key) then activate(ns.modules[key]) end
    end
end)
