-- Core.lua
-- Saved data, item classification, buff state, events and slash commands.

local addonName, ns = ...
local Compat, Data = ns.Compat, ns.Data

-- single global, for debugging (/dump BuffCheck3.state)
_G.BuffCheck3 = ns

ns.state = {}     -- [itemID] = {active = bool, expires = GetTime() timestamp or nil}
ns.bagCounts = {} -- [itemID] = count, trackable consumables currently in bags

local DEFAULTS = {
    shown = true,
    locked = false,
    vertical = false,
    scale = 100,
    glow = false,
    alwaysShow = false,
    showKeybinds = false,
    skipMainHand = false,
}

-- one-time config changes, applied in order; db.configRev counts those done
local CONFIG_MIGRATIONS = {
    -- 4.0.1: Forever lets a main-hand stone/oil work alongside Windfury, so
    -- the old Horde warrior/rogue default of ignoring the main hand is undone
    function(cfg) cfg.skipMainHand = false end,
}

BINDING_HEADER_BUFFCHECK3 = "BuffCheck3"
for i = 1, Data.MAX_BINDINGS do
    _G["BINDING_NAME_CLICK BuffCheck3Slot" .. i .. ":RightButton"] = "Consume slot " .. i
end

function ns:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cfff7f26cBuffCheck3:|r " .. tostring(msg))
end

--=================================================================
-- Saved variables

local function InitDB()
    -- 3.x and earlier saved consumes by item name; 4.0 starts fresh with item IDs
    if type(BuffCheck3_SavedConsumes) == "table" and next(BuffCheck3_SavedConsumes) then
        ns.hadOldData = true
    end
    BuffCheck3_SavedConsumes, BuffCheck3_Config, BuffCheck3_Textures = nil, nil, nil

    local db = BuffCheck3CharDB
    if type(db) ~= "table" or db.version ~= 1 then
        db = { version = 1, consumes = {}, config = {} }
        BuffCheck3CharDB = db
    end
    for i = (db.configRev or 0) + 1, #CONFIG_MIGRATIONS do
        CONFIG_MIGRATIONS[i](db.config)
    end
    db.configRev = #CONFIG_MIGRATIONS
    for k, v in pairs(DEFAULTS) do
        if db.config[k] == nil then
            db.config[k] = v
        end
    end
    ns.db = db
    ns.cfg = db.config
end

--=================================================================
-- Item classification

local itemCache = {} -- [itemID] = {name, spellName, spellID, kind, classID, subclassID}

local eatingNames, foodBuffNames

local function BuildNameSets()
    if eatingNames then return end
    eatingNames, foodBuffNames = {}, {}
    for name in pairs(Data.EatingSpellNamesEnglish) do eatingNames[name] = true end
    for _, id in ipairs(Data.EatingSpellIDs) do
        local name = Compat.GetSpellName(id)
        if name then eatingNames[name] = true end
    end
    for name in pairs(Data.FoodBuffNamesEnglish) do foodBuffNames[name] = true end
    -- the localized name of "Well Fed" only; other food buff names (e.g.
    -- Mana Regeneration) are shared with potions and are matched by ID
    local wellFed = Compat.GetSpellName(19705)
    if wellFed then foodBuffNames[wellFed] = true end
end

local function IsWeaponSpellName(spellName)
    local words = {}
    for word in spellName:gmatch("[%w%-]+") do words[#words + 1] = word end
    if words[1] and Data.WeaponSpellFirstWordsEnglish[words[1]] then
        return true
    end
    for _, word in ipairs(words) do
        if Data.WeaponSpellWordsEnglish[word] then
            return true
        end
    end
    return false
end

-- Returns cached info about an item, or nil if the client hasn't loaded it
-- yet (a load is requested and GET_ITEM_INFO_RECEIVED triggers a rescan).
-- kind is one of "weapon", "food", "buff", "none".
function ns:GetItemData(itemID)
    local data = itemCache[itemID]
    if data then return data end

    local name = Compat.GetItemNameLinkQuality(itemID)
    local spellName, spellID = Compat.GetItemSpell(itemID)
    if not name then
        Compat.RequestItemData(itemID)
        if not spellName then return nil end
    end

    BuildNameSets()
    local classID, subclassID = Compat.GetItemClass(itemID)
    local kind
    if Data.WeaponItems[itemID] then
        kind = "weapon"
    elseif Data.FoodItems[itemID] or (name and Data.FoodItemNamesEnglish[name]) then
        kind = "food"
    elseif not spellName then
        kind = "none"
    elseif eatingNames[spellName] then
        kind = "food"
    elseif IsWeaponSpellName(spellName) then
        kind = "weapon"
    else
        kind = "buff"
    end

    data = {
        name = name,
        spellName = spellName,
        spellID = spellID,
        kind = kind,
        classID = classID,
        subclassID = subclassID,
    }
    if name then
        itemCache[itemID] = data
    end
    return data
end

function ns:GetItemName(itemID)
    return (Compat.GetItemNameLinkQuality(itemID)) or ("item:" .. itemID)
end

-- should this item be offered in the consume list?
function ns:IsTrackable(itemID, data)
    if Data.WeaponItems[itemID] or Data.ExtraItems[itemID] then
        return true
    end
    if not data or data.kind == "none" then
        return false
    end
    return data.kind == "weapon" or data.classID == Data.CLASS_CONSUMABLE or data.classID == Data.CLASS_QUEST
end

function ns:IsWeaponItem(itemID)
    local data = ns:GetItemData(itemID)
    return data ~= nil and data.kind == "weapon"
end

--=================================================================
-- Bags

function ns:ScanBags()
    local counts = {}
    for bag = 0, Compat.LastBag do
        for slot = 1, Compat.GetBagNumSlots(bag) do
            local itemID, count = Compat.GetBagItem(bag, slot)
            if itemID then
                local data = ns:GetItemData(itemID)
                if data and ns:IsTrackable(itemID, data) then
                    counts[itemID] = (counts[itemID] or 0) + (count or 1)
                end
            end
        end
    end
    ns.bagCounts = counts
    if ns.ConsumeList then ns.ConsumeList:Update() end
    if ns.Bar then ns.Bar:UpdateCounts() end
end

--=================================================================
-- Weapons

function ns:IsEnchantable(itemID)
    if not itemID then return false end
    local classID, subclassID = Compat.GetItemClass(itemID)
    return classID == Data.CLASS_WEAPON and Data.EnchantableWeaponSubclasses[subclassID] or false
end

-- which hands need a weapon buff: returns needMH, needOH
function ns:GetWeaponNeeds()
    local mh = ns:IsEnchantable(Compat.GetEquippedItemID(Compat.SLOT_MAINHAND))
    local oh = ns:IsEnchantable(Compat.GetEquippedItemID(Compat.SLOT_OFFHAND))
    return mh and not ns.cfg.skipMainHand, oh
end

local function WeaponState(enchants)
    local needMH, needOH = ns:GetWeaponNeeds()
    local active, expires = true, nil
    for _, hand in ipairs({ needMH and "mh" or false, needOH and "oh" or false }) do
        if hand then
            local e = enchants[hand]
            if not e then
                active = false
            elseif not expires or e < expires then
                expires = e
            end
        end
    end
    if not active then expires = nil end
    return active, expires
end

--=================================================================
-- Buff state

local function FindFoodBuff(buffs)
    for _, b in ipairs(buffs) do
        if Data.FoodBuffSpellIDs[b.spellID] or foodBuffNames[b.name] or b.icon == Data.FoodBuffIcon then
            return b
        end
    end
end

local function FindBuff(byID, byName, itemID, data)
    local b = (data.spellID and byID[data.spellID]) or byName[data.spellName]
    if b then return b end
    local alt = Data.AltBuffs[itemID] or Data.AltBuffs[data.spellName]
    if alt then
        for _, key in ipairs(alt) do
            b = byID[key] or byName[key]
            if b then return b end
        end
    end
end

-- true if buff a lasts longer than buff b (0 = no duration = forever)
local function Outlasts(a, b)
    if a.expires == 0 then return b.expires ~= 0 end
    return b.expires ~= 0 and a.expires > b.expires
end

-- stack groups by member itemID and by English item name, built once
local groupsByItem, groupsByName
local function BuildGroupIndex()
    if groupsByItem then return end
    groupsByItem, groupsByName = {}, {}
    for _, g in ipairs(Data.StackGroups) do
        for _, id in ipairs(g.items or {}) do groupsByItem[id] = g end
        for _, n in ipairs(g.names or {}) do groupsByName[n] = g end
    end
end

local function GroupOf(itemID, data)
    return groupsByItem[itemID] or (data and data.name and groupsByName[data.name])
end

-- the longest-lasting buff from any member of a stack group, or nil
local function GroupBuff(g, byID, byName, tracked)
    local best
    local function consider(b)
        if b and (not best or Outlasts(b, best)) then best = b end
    end
    for _, key in ipairs(g.buffs or {}) do
        consider(byID[key] or byName[key])
    end
    for _, itemID in ipairs(g.items or {}) do
        local data = ns:GetItemData(itemID)
        if data and data.kind == "buff" then
            consider(FindBuff(byID, byName, itemID, data))
        end
    end
    -- name-only members are found through the consume list
    for _, itemID in ipairs(tracked) do
        local data = ns:GetItemData(itemID)
        if data and data.kind == "buff" and GroupOf(itemID, data) == g then
            consider(FindBuff(byID, byName, itemID, data))
        end
    end
    return best
end

-- Reads auras and weapon enchants into ns.state. Returns false (and leaves
-- the previous state alone) when aura data is restricted.
function ns:UpdateStates()
    local buffs = Compat.GetPlayerBuffs()
    if not buffs then return false end
    local enchants = Compat.GetWeaponEnchants()
    BuildNameSets()
    BuildGroupIndex()

    local byID, byName = {}, {}
    for _, b in ipairs(buffs) do
        if b.spellID then byID[b.spellID] = b end
        -- food buffs are only matched by FindFoodBuff; Nightfin Soup and
        -- Mageblood Potion both give a buff named "Mana Regeneration"
        if b.name and not byName[b.name] and not Data.FoodBuffSpellIDs[b.spellID] then
            byName[b.name] = b
        end
    end

    local groupBuffs = {} -- [group] = covering buff, or false
    for _, itemID in ipairs(ns.db.consumes) do
        local st = ns.state[itemID]
        if not st then
            st = {}
            ns.state[itemID] = st
        end
        local data = ns:GetItemData(itemID)
        local active, expires, coveredBy = false, nil, nil
        if data and data.kind == "weapon" then
            if enchants then
                active, expires = WeaponState(enchants)
            else
                active, expires = st.active, st.expires
            end
        elseif data and data.kind ~= "none" then
            local b
            if data.kind == "food" then
                b = FindFoodBuff(buffs)
            else
                b = FindBuff(byID, byName, itemID, data)
                -- a buff that doesn't stack with this one also covers it
                local g = not b and GroupOf(itemID, data)
                if g then
                    groupBuffs[g] = groupBuffs[g] or GroupBuff(g, byID, byName, ns.db.consumes) or false
                    b = groupBuffs[g] or nil
                    coveredBy = b and b.name
                end
            end
            if b then
                active = true
                expires = b.expires > 0 and b.expires or nil
            end
        end
        st.active, st.expires, st.coveredBy = active, expires, coveredBy
    end
    return true
end

-- seconds left on an active consume, or nil if it has no duration
function ns:Remaining(itemID)
    local st = ns.state[itemID]
    if st and st.active and st.expires then
        return st.expires - GetTime()
    end
end

-- consumes to show, in order: missing first, then soon to expire
function ns:GetDisplayList()
    local list = {}
    for _, itemID in ipairs(ns.db.consumes) do
        local st = ns.state[itemID]
        if not st or not st.active then
            list[#list + 1] = itemID
        end
    end
    for _, itemID in ipairs(ns.db.consumes) do
        local st = ns.state[itemID]
        local rem = ns:Remaining(itemID)
        if st and st.active and rem and rem < Data.WARN_SHOW then
            list[#list + 1] = itemID
        end
    end
    return list
end

--=================================================================
-- Refresh

-- Full update: auras, layout, secure attributes. Deferred until combat ends
-- because it touches protected frames.
function ns:Refresh()
    if not ns.ready then return end
    if InCombatLockdown() then
        ns.pendingRefresh = true
        return
    end
    ns.pendingRefresh = false
    ns:UpdateStates()
    ns.Bar:Layout(ns:GetDisplayList())
end

local refreshQueued, scanQueued
function ns:QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.1, function()
        refreshQueued = false
        ns:Refresh()
    end)
end

function ns:QueueBagScan()
    if scanQueued then return end
    scanQueued = true
    C_Timer.After(0.2, function()
        scanQueued = false
        ns:ScanBags()
        ns:QueueRefresh()
    end)
end

function ns:AddConsume(itemID)
    for _, id in ipairs(ns.db.consumes) do
        if id == itemID then return end
    end
    table.insert(ns.db.consumes, itemID)
    ns:QueueRefresh()
end

function ns:RemoveConsume(itemID)
    for i, id in ipairs(ns.db.consumes) do
        if id == itemID then
            table.remove(ns.db.consumes, i)
            break
        end
    end
    ns.state[itemID] = nil
    ns:QueueRefresh()
end

function ns:SetOption(key, value)
    ns.cfg[key] = value
    if InCombatLockdown() then
        ns:Print("Change will apply after combat")
    end
    ns.Bar:ApplyConfig()
    ns:QueueRefresh()
end

--=================================================================
-- Events

local events = CreateFrame("Frame")
ns.events = events

local function OnTick()
    if InCombatLockdown() then
        ns.Bar:UpdateTimers()
    else
        ns:Refresh()
    end
end

local handlers = {}

function handlers.ADDON_LOADED(name)
    if name ~= addonName then return end
    InitDB()
end

function handlers.PLAYER_LOGIN()
    ns.Bar:Create()
    ns.Options:Create()
    ns.ready = true
    ns:ScanBags()
    ns:Refresh()
    C_Timer.NewTicker(1, OnTick)
    if ns.hadOldData then
        ns:Print("Updated to 4.0 - your consume list was reset. Use /bc update to add consumes again.")
    end
end

function handlers.PLAYER_ENTERING_WORLD() ns:QueueRefresh() end
function handlers.ZONE_CHANGED_NEW_AREA() ns:QueueRefresh() end
function handlers.BAG_UPDATE_DELAYED() ns:QueueBagScan() end
function handlers.GET_ITEM_INFO_RECEIVED() ns:QueueBagScan() end
function handlers.UNIT_AURA() ns:QueueRefresh() end
function handlers.UNIT_INVENTORY_CHANGED() ns:QueueRefresh() end
function handlers.PLAYER_EQUIPMENT_CHANGED() ns:QueueRefresh() end
function handlers.UPDATE_BINDINGS() ns.Bar:UpdateBindings() end
function handlers.BAG_UPDATE_COOLDOWN() ns.Bar:UpdateCooldowns() end

function handlers.CVAR_UPDATE(name)
    if name == "ActionButtonUseKeyDown" or name == "ACTION_BUTTON_USE_KEY_DOWN" then
        ns.Bar:RegisterClicks()
    end
end

function handlers.PLAYER_REGEN_DISABLED()
    ns.Bar:SetCombat(true)
end

function handlers.PLAYER_REGEN_ENABLED()
    ns.Bar:SetCombat(false)
    ns.Bar:ApplyConfig()
    ns:Refresh()
end

for event in pairs(handlers) do
    if event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" then
        events:RegisterUnitEvent(event, "player")
    else
        events:RegisterEvent(event)
    end
end

events:SetScript("OnEvent", function(_, event, ...)
    if event ~= "ADDON_LOADED" and event ~= "PLAYER_LOGIN" and not ns.ready then return end
    handlers[event](...)
end)

--=================================================================
-- Slash commands

local function ParseItemID(text)
    return tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
end

local function PrintDebug(rest)
    if rest and rest:lower() == "buffs" then
        local buffs = Compat.GetPlayerBuffs()
        if not buffs then
            ns:Print("auras are restricted right now")
            return
        end
        for _, b in ipairs(buffs) do
            ns:Print(("  %s (spell %s, icon %s)%s"):format(tostring(b.name), tostring(b.spellID), tostring(b.icon),
                b.expires > 0 and (", %ds left"):format(b.expires - GetTime()) or ""))
        end
        return
    end
    local itemID = rest and ParseItemID(rest)
    if itemID then
        local data = ns:GetItemData(itemID)
        local classID, subclassID = Compat.GetItemClass(itemID)
        ns:Print(("item %d: %s"):format(itemID, ns:GetItemName(itemID)))
        ns:Print(("  class %s / subclass %s"):format(tostring(classID), tostring(subclassID)))
        if data then
            ns:Print(("  spell %s (%s) -> kind %s, trackable %s"):format(
                tostring(data.spellName), tostring(data.spellID), data.kind, tostring(ns:IsTrackable(itemID, data))))
        else
            ns:Print("  not cached yet - try again in a moment")
        end
        return
    end

    ns:Print(("interface %s, project %s, forever %s"):format(
        tostring(Compat.Interface), tostring(WOW_PROJECT_ID), tostring(Compat.IsForever)))
    local names = {}
    for label in pairs(Compat.Backends) do names[#names + 1] = label end
    table.sort(names)
    for _, label in ipairs(names) do
        ns:Print(("  %s -> %s"):format(label, Compat.Backends[label]))
    end
    ns:Print(("  issecretvalue %s, in combat %s, auras readable %s"):format(
        tostring(_G.issecretvalue ~= nil), tostring(InCombatLockdown()), tostring(Compat.GetPlayerBuffs() ~= nil)))
    local enchants = Compat.GetWeaponEnchants()
    local needMH, needOH = ns:GetWeaponNeeds()
    ns:Print(("  weapon enchants readable %s, need MH %s / OH %s"):format(
        tostring(enchants ~= nil), tostring(needMH), tostring(needOH)))
    for _, id in ipairs(ns.db.consumes) do
        local st = ns.state[id] or {}
        local data = ns:GetItemData(id)
        ns:Print(("  %s [%s] active %s, %s%s"):format(ns:GetItemName(id), data and data.kind or "?",
            tostring(st.active), st.expires and ("%ds left"):format(st.expires - GetTime()) or "no timer",
            st.coveredBy and (", covered by " .. st.coveredBy) or ""))
    end
end

local COMMANDS = "update, options, show, hide, lock, unlock, vertical, horizontal, resize <n>, reset, missing, debug [item | buffs]"

SLASH_BUFFCHECK1 = "/bc"
SLASH_BUFFCHECK2 = "/buffcheck"
SlashCmdList.BUFFCHECK = function(msg)
    local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()

    if cmd == "update" then
        ns.ConsumeList:Show()
    elseif cmd == "options" then
        ns.Options:Open()
    elseif cmd == "show" then
        ns:SetOption("shown", true)
    elseif cmd == "hide" then
        ns:SetOption("shown", false)
        if ns.cfg.alwaysShow and Compat.InRaidInstance() then
            ns:Print("Disable 'Always show in raids' to hide")
        end
    elseif cmd == "lock" then
        ns:SetOption("locked", true)
        ns:Print("Interface locked")
    elseif cmd == "unlock" then
        ns:SetOption("locked", false)
        ns:Print("Interface unlocked")
    elseif cmd == "vertical" then
        ns:SetOption("vertical", true)
    elseif cmd == "horizontal" then
        ns:SetOption("vertical", false)
    elseif cmd == "resize" then
        local size = tonumber(rest)
        if size and size >= 25 and size <= 400 then
            ns:SetOption("scale", size)
        else
            ns:Print("Usage: /bc resize <25-400>, default is 100")
        end
    elseif cmd == "reset" then
        ns.cfg.point = nil
        ns:SetOption("locked", false)
        ns:Print("Position reset")
    elseif cmd == "missing" then
        local any = false
        for _, itemID in ipairs(ns.db.consumes) do
            if Compat.GetItemCount(itemID) == 0 then
                ns:Print("missing " .. ns:GetItemName(itemID))
                any = true
            end
        end
        if not any then ns:Print("Nothing missing") end
    elseif cmd == "debug" then
        PrintDebug(rest ~= "" and rest:gsub("^item%s*", "") or nil)
    else
        ns:Print("Options: " .. COMMANDS)
    end
end
