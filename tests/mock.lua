-- Minimal WoW API mock for smoke-testing BuffCheck3 outside the game.
-- MODE = "era" or "forever" selects which APIs exist.

local MODE = MODE or "era"
local T = { now = 1000, combat = false, auraSecret = false, log = {}, blocked = {} }
_G.T = T

local function noop() end

-- frames ------------------------------------------------------------------
local PROTECTED = {
    Show = true, Hide = true, SetShown = true, SetPoint = true, ClearAllPoints = true,
    SetAttribute = true, SetSize = true, SetScale = true, EnableMouse = true,
    RegisterForClicks = true, SetWidth = true, SetHeight = true,
}

local frames = {}
T.frames = frames
local FrameMT = {}

local function isProtected(f)
    if rawget(f, "__secure") then return true end
    for _, c in ipairs(rawget(f, "__children") or {}) do
        if isProtected(c) then return true end
    end
    return false
end

local methods = {}
function methods:Show() self.__shown = true end
function methods:Hide() self.__shown = false end
function methods:SetShown(v) self.__shown = v and true or false end
function methods:IsShown() return self.__shown end
function methods:IsVisible() return self.__shown end
function methods:GetName() return self.__name end
function methods:SetAttribute(k, v) self.__attr[k] = v end
function methods:GetAttribute(k) return self.__attr[k] end
function methods:SetScript(k, fn) self.__scripts[k] = fn end
function methods:GetScript(k) return self.__scripts[k] end
function methods:RegisterEvent(e) self.__events[e] = true end
function methods:RegisterUnitEvent(e) self.__events[e] = true end
function methods:GetFrameLevel() return 1 end
function methods:GetSize() return 32, 32 end
function methods:SetPoint(...) self.__point = { ... } end
function methods:GetPoint() local p = self.__point or {} return p[1] or "CENTER", nil, p[3] or "CENTER", p[4] or 0, p[5] or 0 end
function methods:SetChecked(v) self.__checked = v end
function methods:GetChecked() return self.__checked end
function methods:SetText(t) self.__text = t end
function methods:GetText() return self.__text end
function methods:IsPlaying() return self.__playing or false end
function methods:Play() self.__playing = true end
function methods:Stop() self.__playing = false end
function methods:GetParent() return self.__parent end
function methods:SetParent(p) self.__parent = p end
function methods:GetID() return "cat" end

local function newObject(kind, name, parent, template)
    local f = setmetatable({
        __kind = kind, __name = name, __parent = parent, __attr = {}, __scripts = {}, __events = {},
        __children = {}, __shown = true, __secure = template and tostring(template):find("Secure") ~= nil,
    }, FrameMT)
    if parent and parent.__children then table.insert(parent.__children, f) end
    if name then _G[name] = f end
    frames[#frames + 1] = f
    return f
end

function methods:CreateTexture() return newObject("Texture", nil, self) end
function methods:CreateFontString() return newObject("FontString", nil, self) end
function methods:CreateAnimationGroup() return newObject("AnimationGroup", nil, nil) end
function methods:CreateAnimation() return newObject("Animation", nil, nil) end
function methods:CreateMaskTexture() return newObject("Texture", nil, self) end

FrameMT.__index = function(f, k)
    local m = methods[k]
    if PROTECTED[k] then
        return function(self, ...)
            if T.combat and isProtected(self) then
                T.blocked[#T.blocked + 1] = tostring(rawget(self, "__name") or rawget(self, "__kind")) .. ":" .. k
            end
            if m then return m(self, ...) end
        end
    end
    return m or noop
end

function CreateFrame(kind, name, parent, template)
    if template == "NoSuchTemplate" then error("unknown template") end
    return newObject(kind, name, parent, template)
end

UIParent = newObject("Frame", "UIParent")
GameTooltip = newObject("GameTooltip", "GameTooltip")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) T.log[#T.log + 1] = msg end }
UISpecialFrames = {}
tinsert = table.insert
strmatch = string.match
BackdropTemplateMixin = {}
SlashCmdList = {}

-- timers --------------------------------------------------------------------
T.timers = {}
C_Timer = {
    After = function(_, fn) T.timers[#T.timers + 1] = fn end,
    NewTicker = function(_, fn) T.ticker = fn end,
}
function T.flush()
    for _ = 1, 10 do
        local pending = T.timers
        T.timers = {}
        if #pending == 0 then return end
        for _, fn in ipairs(pending) do fn() end
    end
end

-- world ---------------------------------------------------------------------
function GetTime() return T.now end
function GetBuildInfo() return "1.0", "1", "", MODE == "forever" and 16001 or 11509 end
function InCombatLockdown() return T.combat end
function IsInInstance() return T.inRaid or false, T.inRaid and "raid" or "none" end
function UnitClass() return "Rogue", T.class or "ROGUE" end
function UnitFactionGroup() return T.faction or "Alliance" end
function GetCVarBool() return T.keyDown or false end
function GetBindingKey(b) return (T.bindings or {})[b] end
function IsShiftKeyDown() return false end
WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC = 1, 2
if MODE == "forever" then
    WOW_PROJECT_CAMELOT = 18
    WOW_PROJECT_ID = 18
    issecretvalue = function(v) return type(v) == "table" and v.__secret == true end
else
    WOW_PROJECT_ID = 2
end
NUM_BAG_SLOTS = 4

-- items ---------------------------------------------------------------------
-- T.items[id] = {name, quality, classID, subclassID, spell, spellID, icon}
T.items = {}
T.bags = {}      -- T.bags[bag] = { {id, count}, ... }
T.equipped = {}  -- [16] = itemID
T.buffs = {}     -- { {name, spellID, icon, expires} }
T.enchants = { false, 0, false, 0 }

local function itemInfo(id)
    local it = T.items[id]
    if not it or it.uncached then return nil end
    return it.name, "|Hitem:" .. id .. "|h[" .. it.name .. "]|h", it.quality or 1
end
local function itemInstant(id)
    local it = T.items[id]
    if not it then return end
    return id, "", "", "", it.icon or 1, it.classID or 0, it.subclassID or 0
end
local function itemSpell(id)
    local it = T.items[id]
    if not it or it.uncached then return end
    return it.spell, it.spellID
end
local function itemCount(id)
    local n = 0
    for _, bag in pairs(T.bags) do
        for _, s in ipairs(bag) do if s[1] == id then n = n + s[2] end end
    end
    return n
end

C_Item = {
    GetItemInfoInstant = itemInstant,
    GetItemIconByID = function(id) return (T.items[id] or {}).icon or 134400 end,
    GetItemQualityColor = function() return 1, 1, 1 end,
    RequestLoadItemDataByID = function(id) T.requested = (T.requested or 0) + 1 end,
    GetItemCount = itemCount,
}
C_Container = {
    GetContainerNumSlots = function(bag) return #(T.bags[bag] or {}) end,
    GetContainerItemInfo = function(bag, slot)
        local s = (T.bags[bag] or {})[slot]
        if s then return { itemID = s[1], stackCount = s[2] } end
    end,
}
C_UnitAuras = {}
local function auraAt(i)
    local b = T.buffs[i]
    if not b then return end
    local secret = T.auraSecret and { __secret = true } or nil
    return { name = secret or b[1], spellId = secret or b[2], icon = b[3] or 1, expirationTime = secret or b[4] or 0, duration = 0 }
end

if MODE == "forever" then
    C_Item.GetItemInfo = itemInfo
    C_Item.GetItemSpell = itemSpell
    C_Item.GetItemCooldown = function() return 0, 0, 1 end
    C_Spell = { GetSpellName = function(id) return ({ [433] = "Food", [19705] = "Well Fed" })[id] end }
    C_UnitAuras.GetAuraDataByIndex = function(_, i)
        if T.auraThrows then error("Auras cannot be accessed when secret while tainted") end
        return auraAt(i)
    end
    Settings = {
        RegisterCanvasLayoutCategory = function() return { GetID = function() return 1 end } end,
        RegisterAddOnCategory = noop,
        OpenToCategory = function() T.optionsOpened = true end,
    }
else
    GetItemInfo = itemInfo
    GetItemSpell = itemSpell
    C_Container.GetItemCooldown = function() return 0, 0, 1 end
    GetSpellInfo = function(id) return ({ [433] = "Food", [19705] = "Well Fed" })[id] end
    UnitBuff = function(_, i)
        local b = T.buffs[i]
        if not b then return end
        return b[1], b[3] or 1, 0, nil, 0, b[4] or 0, nil, nil, nil, b[2]
    end
    InterfaceOptions_AddCategory = noop
    InterfaceOptionsFrame_OpenToCategory = function() T.optionsOpened = true end
end

function GetWeaponEnchantInfo()
    local e = T.enchants
    if T.auraSecret and MODE == "forever" then
        local s = { __secret = true }
        return s, s, nil, nil, s, s
    end
    return e[1], e[2], 0, 0, e[3], e[4]
end
function GetInventoryItemID(_, slot) return T.equipped[slot] end

-- events --------------------------------------------------------------------
function T.fire(event, ...)
    for _, f in ipairs(frames) do
        if f.__events[event] and f.__scripts.OnEvent then
            f.__scripts.OnEvent(f, event, ...)
        end
    end
    T.flush()
end

function T.tick(seconds)
    T.now = T.now + (seconds or 1)
    if T.ticker then T.ticker() end
    T.flush()
end
