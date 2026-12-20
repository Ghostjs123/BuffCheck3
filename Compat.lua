-- Compat.lua
-- Every Blizzard API BuffCheck3 depends on is resolved here, by feature
-- detection rather than version checks. When Blizzard moves or removes an
-- API, this is the only file that should need to change.

local _, ns = ...

local Compat = {}
ns.Compat = Compat

local C_UnitAuras = _G.C_UnitAuras

-- records which backend each API resolved to, for /bc debug
Compat.Backends = {}

-- returns the first of the named functions that exists ("C_Item.GetItemInfo" or "GetItemInfo")
local function resolve(label, ...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        local lib, key = name:match("^([%w_]+)%.([%w_]+)$")
        local fn
        if lib then
            fn = _G[lib] and _G[lib][key]
        else
            fn = _G[name]
        end
        if type(fn) == "function" then
            Compat.Backends[label] = name
            return fn
        end
    end
    Compat.Backends[label] = "MISSING"
end

--=================================================================
-- Client info

Compat.Interface = select(4, GetBuildInfo())
Compat.IsForever = _G.WOW_PROJECT_CAMELOT ~= nil and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_CAMELOT

--=================================================================
-- Secret values (Midnight-era restrictions, active on Forever)

local issecretvalue = _G.issecretvalue

function Compat.IsSecret(value)
    if issecretvalue then
        return issecretvalue(value) and true or false
    end
    return false
end

-- true if any of the given values are secret
function Compat.AnySecret(...)
    if not issecretvalue then
        return false
    end
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then
            return true
        end
    end
    return false
end

--=================================================================
-- Items

local GetItemInfo = resolve("GetItemInfo", "C_Item.GetItemInfo", "GetItemInfo")
local GetItemInfoInstant = resolve("GetItemInfoInstant", "C_Item.GetItemInfoInstant", "GetItemInfoInstant")
local GetItemSpell = resolve("GetItemSpell", "C_Item.GetItemSpell", "GetItemSpell")
local GetItemIcon = resolve("GetItemIcon", "C_Item.GetItemIconByID", "GetItemIcon")
local GetItemCount = resolve("GetItemCount", "C_Item.GetItemCount", "GetItemCount")
local GetItemQualityColor = resolve("GetItemQualityColor", "C_Item.GetItemQualityColor", "GetItemQualityColor")
local GetItemCooldown = resolve("GetItemCooldown", "C_Item.GetItemCooldown", "C_Container.GetItemCooldown", "GetItemCooldown")
local RequestLoadItemDataByID = resolve("RequestLoadItemDataByID", "C_Item.RequestLoadItemDataByID")

-- name, link, quality (nil until the item is cached)
function Compat.GetItemNameLinkQuality(itemID)
    if not GetItemInfo then return end
    local name, link, quality = GetItemInfo(itemID)
    return name, link, quality
end

-- classID, subclassID (always available, no cache needed)
function Compat.GetItemClass(itemID)
    if not GetItemInfoInstant then return end
    local _, _, _, _, _, classID, subclassID = GetItemInfoInstant(itemID)
    return classID, subclassID
end

-- spellName, spellID of the item's use effect
function Compat.GetItemSpell(itemID)
    if not GetItemSpell then return end
    return GetItemSpell(itemID)
end

function Compat.GetItemIcon(itemID)
    if not GetItemIcon then return end
    return GetItemIcon(itemID)
end

function Compat.GetItemCount(itemID)
    if not GetItemCount then return 0 end
    return GetItemCount(itemID) or 0
end

function Compat.GetItemQualityColor(quality)
    if quality and GetItemQualityColor then
        local r, g, b = GetItemQualityColor(quality)
        if r then return r, g, b end
    end
    return 1, 1, 1
end

-- start, duration; nil if unavailable or secret
function Compat.GetItemCooldown(itemID)
    if not GetItemCooldown then return end
    local start, duration = GetItemCooldown(itemID)
    if Compat.AnySecret(start, duration) then return end
    return start, duration
end

function Compat.RequestItemData(itemID)
    if RequestLoadItemDataByID then
        RequestLoadItemDataByID(itemID)
    end
end

--=================================================================
-- Bags

local GetContainerNumSlots = resolve("GetContainerNumSlots", "C_Container.GetContainerNumSlots", "GetContainerNumSlots")
local GetContainerItemInfo = resolve("GetContainerItemInfo", "C_Container.GetContainerItemInfo", "GetContainerItemInfo")

Compat.LastBag = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4

-- itemID, stackCount for a bag slot, or nil
function Compat.GetBagItem(bag, slot)
    if not GetContainerItemInfo then return end
    local info, count, _, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, slot)
    if type(info) == "table" then
        return info.itemID, info.stackCount
    elseif info then
        -- legacy multi-return API
        return itemID, count
    end
end

function Compat.GetBagNumSlots(bag)
    if not GetContainerNumSlots then return 0 end
    return GetContainerNumSlots(bag) or 0
end

--=================================================================
-- Spells

local GetSpellName = resolve("GetSpellName", "C_Spell.GetSpellName")
local LegacyGetSpellInfo = _G.GetSpellInfo

function Compat.GetSpellName(spellID)
    if GetSpellName then
        return GetSpellName(spellID)
    elseif LegacyGetSpellInfo then
        return (LegacyGetSpellInfo(spellID))
    end
end

--=================================================================
-- Auras

local GetAuraDataByIndex = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
local UnitBuff = _G.UnitBuff
Compat.Backends.Auras = GetAuraDataByIndex and "C_UnitAuras.GetAuraDataByIndex"
    or (UnitBuff and "UnitBuff") or "MISSING"

-- Returns an array of the player's buffs as {name, spellID, icon, expires},
-- or nil if aura data is currently restricted (secret).
-- expires is a GetTime() timestamp, or 0 for buffs without a duration.
function Compat.GetPlayerBuffs()
    local buffs = {}
    for i = 1, 255 do
        local name, icon, expires, spellID
        if GetAuraDataByIndex then
            -- when auras are restricted the client may raise an error
            -- ("Auras cannot be accessed when secret") instead of
            -- returning secret values
            local ok, aura = pcall(GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return nil end
            if not aura then break end
            name, icon, expires, spellID = aura.name, aura.icon, aura.expirationTime, aura.spellId
        elseif UnitBuff then
            local n, ic, _, _, _, exp, _, _, _, sid = UnitBuff("player", i)
            if not n then break end
            name, icon, expires, spellID = n, ic, exp, sid
        else
            break
        end
        if Compat.AnySecret(name, spellID, expires, icon) then
            return nil
        end
        buffs[#buffs + 1] = { name = name, spellID = spellID, icon = icon, expires = expires or 0 }
    end
    return buffs
end

--=================================================================
-- Weapon enchants

local GetWeaponEnchantInfo = _G.GetWeaponEnchantInfo

Compat.SLOT_MAINHAND = _G.INVSLOT_MAINHAND or 16
Compat.SLOT_OFFHAND = _G.INVSLOT_OFFHAND or 17

-- Returns {mh = expires|false, oh = expires|false} with GetTime()
-- timestamps, or nil if unavailable or restricted.
function Compat.GetWeaponEnchants()
    if not GetWeaponEnchantInfo then return end
    local hasMH, mhLeft, _, _, hasOH, ohLeft = GetWeaponEnchantInfo()
    if Compat.AnySecret(hasMH, mhLeft, hasOH, ohLeft) then return end
    local now = GetTime()
    return {
        mh = hasMH and mhLeft and (now + mhLeft / 1000) or false,
        oh = hasOH and ohLeft and (now + ohLeft / 1000) or false,
    }
end

function Compat.GetEquippedItemID(slot)
    return GetInventoryItemID("player", slot)
end

--=================================================================
-- Player / world

function Compat.GetPlayerClassToken()
    local _, token = UnitClass("player")
    return token
end

function Compat.GetPlayerFaction()
    return (UnitFactionGroup("player"))
end

function Compat.InRaidInstance()
    local inInstance, instanceType = IsInInstance()
    return inInstance and instanceType == "raid"
end

--=================================================================
-- Options panel

local Settings = _G.Settings

-- Registers a canvas frame in the game's options UI. Returns an opener function.
function Compat.RegisterOptionsPanel(frame, name)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(frame, name)
        Settings.RegisterAddOnCategory(category)
        Compat.Backends.Options = "Settings"
        return function()
            Settings.OpenToCategory(category:GetID())
        end
    elseif _G.InterfaceOptions_AddCategory then
        frame.name = name
        _G.InterfaceOptions_AddCategory(frame)
        Compat.Backends.Options = "InterfaceOptions"
        return function()
            _G.InterfaceOptionsFrame_OpenToCategory(frame)
            _G.InterfaceOptionsFrame_OpenToCategory(frame)
        end
    end
    Compat.Backends.Options = "MISSING"
end
