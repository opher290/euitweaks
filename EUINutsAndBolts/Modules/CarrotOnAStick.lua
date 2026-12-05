if EUI_CLIENT_BLOCKED then return end
-- Carrot on a Stick: equips the carrot while you are mounted and puts your gear back when you dismount.
-- Never swaps in combat; the swap waits for combat to end. Needs the carrot in your bags.
local ADDON, ns = ...

local CARROT = 11122
local TRINKET = { 13, 14 }
local OFFHAND = 17
local OFFHAND_LOCS = { INVTYPE_HOLDABLE = true, INVTYPE_SHIELD = true, INVTYPE_WEAPONOFFHAND = true }

local mod = ns.RegisterModule("carrot", {
    name = "Carrot on a Stick",
    defaults = {
        trinket = 14,         -- slot replaced when both trinket slots are full: 13 (top) or 14 (bottom)
        announce = true,
        swappedSlot = false,  -- slot the carrot took, or false when no swap is active (kept so a reload restores gear)
        swappedItem = false,  -- item that was there before, or false if the slot was empty
    },
})

-- Pure decision logic ------------------------------------------------------------------------------------
-- Where does the carrot go? Returns slot, or nil plus a reason.
function mod.PickSlot(equipLoc, slotItems, mainHandLoc, pref)
    if equipLoc == "INVTYPE_TRINKET" then
        for _, s in ipairs(TRINKET) do
            if slotItems[s] == CARROT then return nil, "equipped" end
        end
        for _, s in ipairs(TRINKET) do
            if not slotItems[s] then return s end
        end
        return (pref == 13) and 13 or 14
    elseif OFFHAND_LOCS[equipLoc] then
        if slotItems[OFFHAND] == CARROT then return nil, "equipped" end
        if mainHandLoc == "INVTYPE_2HWEAPON" then return nil, "twohander" end
        return OFFHAND
    end
    return nil, "unknownslot"
end

-- "equip", "restore", "wait" (in combat) or nil.
function mod.Decide(mounted, onTaxi, inCombat, swapped)
    local want = mounted and not onTaxi
    if want and not swapped then return inCombat and "wait" or "equip" end
    if not want and swapped then return inCombat and "wait" or "restore" end
end

-- Game access --------------------------------------------------------------------------------------------
local function say(msg)
    if ns.Config("carrot").announce then ns.Print(msg) end
end

local function findInBags(itemId)
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            if C_Container.GetContainerItemID(bag, slot) == itemId then return bag, slot end
        end
    end
end

local function slotItems()
    local t = {}
    for _, s in ipairs({ 13, 14, 16, 17 }) do t[s] = GetInventoryItemID("player", s) end
    return t
end

-- Swaps the bag item into the slot; the item that was there lands where the bag item was.
local function swapIn(bag, bslot, invSlot)
    ClearCursor()
    C_Container.PickupContainerItem(bag, bslot)
    if not CursorHasItem() then return false end
    PickupInventoryItem(invSlot)
    ClearCursor()
    return true
end

local function unequipToBags(invSlot)
    ClearCursor()
    PickupInventoryItem(invSlot)
    if not CursorHasItem() then return false end
    PutItemInBackpack()
    if CursorHasItem() then ClearCursor(); return false end -- backpack full
    return true
end

local busy = false

local function doEquip()
    local cfg = ns.Config("carrot")
    local bag, bslot = findInBags(CARROT)
    if not bag then return end
    local items = slotItems()
    local loc = select(4, C_Item.GetItemInfoInstant(CARROT))
    local mainLoc
    if items[16] then mainLoc = select(4, C_Item.GetItemInfoInstant(items[16])) end
    local slot, why = mod.PickSlot(loc, items, mainLoc, cfg.trinket)
    if not slot then
        if why == "twohander" then
            say("Carrot on a Stick not equipped: you hold a two-handed weapon and the carrot needs the off-hand.")
        elseif why == "unknownslot" then
            say("Carrot on a Stick not equipped: unexpected item type (" .. tostring(loc) .. ").")
        end
        return
    end
    local prev = items[slot] or false
    if swapIn(bag, bslot, slot) then
        cfg.swappedSlot = slot
        cfg.swappedItem = prev
        say("Carrot on a Stick equipped.")
    end
end

local function doRestore()
    local cfg = ns.Config("carrot")
    local slot, prev = cfg.swappedSlot, cfg.swappedItem
    if not slot then return end
    local worn = GetInventoryItemID("player", slot)
    local ok = true
    if worn == CARROT then
        if prev then
            local bag, bslot = findInBags(prev)
            if bag then
                ok = swapIn(bag, bslot, slot)
            else
                say("Could not find your previous item in your bags; the carrot stays on.")
                ok = false
            end
        else
            ok = unequipToBags(slot)
            if not ok then say("Bags full: the carrot stays on until there is room.") end
        end
    end
    if ok then
        cfg.swappedSlot = false
        cfg.swappedItem = false
        if worn == CARROT then say("Previous gear back on.") end
    end
end

local function evaluate()
    if busy or not mod.active then return end
    local cfg = ns.Config("carrot")
    local act = mod.Decide(IsMounted() and true or false, UnitOnTaxi("player") and true or false,
        InCombatLockdown() and true or false, cfg.swappedSlot)
    if act == "equip" then busy = true; doEquip(); busy = false
    elseif act == "restore" then busy = true; doRestore(); busy = false end
end

local function later() C_Timer.After(0.3, evaluate) end

mod.events = {
    PLAYER_MOUNT_DISPLAY_CHANGED = later,
    PLAYER_REGEN_ENABLED = later,
    PLAYER_ENTERING_WORLD = function() C_Timer.After(2, evaluate) end,
}

function mod:OnEnable() C_Timer.After(2, evaluate) end
