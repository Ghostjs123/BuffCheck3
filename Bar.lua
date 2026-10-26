-- Bar.lua
-- The consume bar. Slots are secure buttons, so anything that shows, hides,
-- moves or re-targets them only runs out of combat. In combat only text,
-- cooldowns, alpha and animations are updated.

local _, ns = ...
local Compat, Data = ns.Compat, ns.Data
local LCG = LibStub("LibCustomGlow-1.0", true)

local Bar = {}
ns.Bar = Bar

local SIZE = 32
local STEP = 33 -- slot size + gap
local PAD = 11  -- inset from the backdrop edge
local GLOW_COLOR = { 0.95, 0.95, 0.32, 1 }

local BACKDROP = {
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true,
    tileEdge = true,
    tileSize = 32,
    edgeSize = 32,
    insets = { left = 11, right = 12, top = 12, bottom = 11 },
}

local slots = {}
Bar.slots = slots

--=================================================================
-- Helpers

local function FormatDuration(seconds)
    seconds = math.floor(seconds)
    if seconds <= 0 then
        return ""
    elseif seconds > 60 then
        return math.floor(seconds / 60 + 0.5) .. "m"
    end
    return tostring(seconds)
end

local function AbbreviateKey(key)
    return (key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A"))
end

local function BindingFor(i)
    return "CLICK BuffCheck3Slot" .. i .. ":RightButton"
end

local function WeaponMacro(itemID, invSlot)
    return ("/use item:%d\n/use %d"):format(itemID, invSlot)
end

local function SetGlow(b, on)
    if not LCG or b.glowing == on then return end
    b.glowing = on
    if on then
        pcall(LCG.ButtonGlow_Start, b, GLOW_COLOR, 0.45)
    else
        pcall(LCG.ButtonGlow_Stop, b)
    end
end

local function UseKeyDown()
    return GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") or false
end

--=================================================================
-- Slots

local function SlotOnEnter(b)
    if not b.itemID then return end
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetItemByID(b.itemID)
    if b.isWeapon then
        local main = b.primaryHand == Compat.SLOT_MAINHAND and "main hand" or "off hand"
        local other = b.primaryHand == Compat.SLOT_MAINHAND and "off hand" or "main hand"
        GameTooltip:AddLine(("Right-click: apply to %s"):format(main), 0.6, 0.8, 1)
        GameTooltip:AddLine(("Shift + Right-click: apply to %s"):format(other), 0.6, 0.8, 1)
    end
    GameTooltip:Show()
end

local function SlotOnLeave()
    GameTooltip:Hide()
end

local function CreateSlot(i)
    local b = CreateFrame("Button", "BuffCheck3Slot" .. i, Bar.frame, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks(UseKeyDown() and "RightButtonDown" or "RightButtonUp")
    b:RegisterForDrag("LeftButton")

    b.icon = b:CreateTexture(nil, "BACKGROUND")
    b.icon:SetAllPoints()

    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints()

    -- text sits above the cooldown swipe
    local overlay = CreateFrame("Frame", nil, b)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(b.cooldown:GetFrameLevel() + 1)

    b.count = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -1, 2)
    b.duration = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.duration:SetPoint("CENTER", 0, 2)
    b.hotkey = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    b.hotkey:SetPoint("TOPLEFT", 2, -2)

    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    -- expiring soon: pulse the icon (an animation, safe in combat)
    b.flash = b.icon:CreateAnimationGroup()
    b.flash:SetLooping("BOUNCE")
    local fade = b.flash:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.2)
    fade:SetDuration(0.5)

    b:SetScript("OnEnter", SlotOnEnter)
    b:SetScript("OnLeave", SlotOnLeave)
    b:SetScript("OnDragStart", function() Bar:StartMoving() end)
    b:SetScript("OnDragStop", function() Bar:StopMoving() end)

    slots[i] = b
    return b
end

-- point a slot at an item; out of combat only
local function AssignSlot(b, itemID)
    local isWeapon = ns:IsWeaponItem(itemID)
    local key
    if isWeapon then
        local needMH, needOH = ns:GetWeaponNeeds()
        local primary = (needMH or not needOH) and Compat.SLOT_MAINHAND or Compat.SLOT_OFFHAND
        local secondary = primary == Compat.SLOT_MAINHAND and Compat.SLOT_OFFHAND or Compat.SLOT_MAINHAND
        key = ("w%d:%d"):format(itemID, primary)
        if b.attrKey ~= key then
            b:SetAttribute("item", nil)
            b:SetAttribute("type", "macro")
            b:SetAttribute("macrotext", WeaponMacro(itemID, primary))
            b:SetAttribute("shift-macrotext", WeaponMacro(itemID, secondary))
        end
        b.primaryHand = primary
    else
        key = "i" .. itemID
        if b.attrKey ~= key then
            b:SetAttribute("macrotext", nil)
            b:SetAttribute("shift-macrotext", nil)
            b:SetAttribute("type", "item")
            b:SetAttribute("item", "item:" .. itemID)
        end
    end
    b.attrKey = key
    b.itemID = itemID
    b.isWeapon = isWeapon
    b.icon:SetTexture(Compat.GetItemIcon(itemID))
end

local function ClearSlot(b)
    b:Hide()
    b:SetAttribute("type", nil)
    b.attrKey = nil
    b.itemID = nil
    b.flash:Stop()
    SetGlow(b, false)
end

--=================================================================
-- Frame

function Bar:Create()
    local f = CreateFrame("Frame", "BuffCheck3Frame", UIParent, "BackdropTemplate")
    f:SetSize(54, 54)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() Bar:StartMoving() end)
    f:SetScript("OnDragStop", function() Bar:StopMoving() end)
    self.frame = f
    self:ApplyConfig()
end

function Bar:StartMoving()
    if ns.cfg.locked or InCombatLockdown() then return end
    self.moving = true
    self.frame:StartMoving()
end

function Bar:StopMoving()
    if not self.moving then return end
    self.moving = false
    self.frame:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self.frame:GetPoint()
    ns.cfg.point = { point, relativePoint, x, y }
end

function Bar:ApplyPosition()
    local f, p = self.frame, ns.cfg.point
    f:ClearAllPoints()
    if p then
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        f:SetPoint("CENTER")
    end
end

-- scale, lock, position and click registration; out of combat only
function Bar:ApplyConfig()
    local f = self.frame
    if not f or InCombatLockdown() then return end
    f:SetScale(ns.cfg.scale / 100)
    if ns.cfg.locked then
        f:SetBackdrop(nil)
        f:EnableMouse(false)
    else
        f:SetBackdrop(BACKDROP)
        f:EnableMouse(true)
    end
    self:ApplyPosition()
    self:RegisterClicks()
end

-- keybinds fire on key down or key up depending on this CVar
function Bar:RegisterClicks()
    if InCombatLockdown() then return end
    local clicks = UseKeyDown() and "RightButtonDown" or "RightButtonUp"
    for _, b in ipairs(slots) do
        b:RegisterForClicks(clicks)
    end
end

function Bar:SetCombat(inCombat)
    if self.frame then
        self.frame:SetAlpha(inCombat and 0.4 or 1)
    end
end

-- lay out the given itemIDs; out of combat only
function Bar:Layout(list)
    local f = self.frame
    if not f or InCombatLockdown() then return end

    local n = #list
    for i, itemID in ipairs(list) do
        local b = slots[i] or CreateSlot(i)
        AssignSlot(b, itemID)
        b:ClearAllPoints()
        if ns.cfg.vertical then
            b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -PAD - STEP * (i - 1))
        else
            b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + STEP * (i - 1), -PAD)
        end
        b:Show()
    end
    for i = n + 1, #slots do
        if slots[i].itemID then ClearSlot(slots[i]) end
    end

    local length = 52 + STEP * (math.max(n, 1) - 1)
    if ns.cfg.vertical then
        f:SetSize(52, length)
    else
        f:SetSize(length, 52)
    end

    -- hidden while everything is active, unless unlocked so it can be moved
    local wanted = ns.cfg.shown or (ns.cfg.alwaysShow and Compat.InRaidInstance())
    f:SetShown(wanted and (n > 0 or not ns.cfg.locked))

    self:UpdateCounts()
    self:UpdateCooldowns()
    self:UpdateTimers()
    self:UpdateBindings()
    self:UpdateGlow()
end

--=================================================================
-- Combat-safe updates

function Bar:UpdateCounts()
    for _, b in ipairs(slots) do
        if b.itemID then
            b.count:SetText(Compat.GetItemCount(b.itemID))
        end
    end
end

function Bar:UpdateCooldowns()
    for _, b in ipairs(slots) do
        if b.itemID then
            local start, duration = Compat.GetItemCooldown(b.itemID)
            if start and duration and duration > 0 then
                b.cooldown:SetCooldown(start, duration)
            elseif b.cooldown.Clear then
                b.cooldown:Clear()
            end
        end
    end
end

-- duration text and flashing, from timestamps recorded out of combat
function Bar:UpdateTimers()
    for _, b in ipairs(slots) do
        if b.itemID then
            local rem = ns:Remaining(b.itemID)
            b.duration:SetText(rem and FormatDuration(rem) or "")
            local flash = rem ~= nil and rem < Data.WARN_FLASH
            if flash and not b.flash:IsPlaying() then
                b.flash:Play()
            elseif not flash and b.flash:IsPlaying() then
                b.flash:Stop()
            end
        end
    end
end

function Bar:UpdateBindings()
    for i, b in ipairs(slots) do
        local text = ""
        if ns.cfg.showKeybinds and i <= Data.MAX_BINDINGS then
            local key = GetBindingKey(BindingFor(i))
            text = key and AbbreviateKey(key) or tostring(i)
        end
        b.hotkey:SetText(text)
    end
end

-- glow missing consumes in raids; out of combat only
function Bar:UpdateGlow()
    local glow = ns.cfg.glow and Compat.InRaidInstance()
    for _, b in ipairs(slots) do
        local st = b.itemID and ns.state[b.itemID]
        SetGlow(b, glow and b.itemID ~= nil and not (st and st.active))
    end
end
