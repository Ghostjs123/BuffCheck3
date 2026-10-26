-- Options.lua
-- Options panel, registered in the game's settings UI ("/bc options").

local _, ns = ...
local Compat = ns.Compat

local Options = {}
ns.Options = Options

local CHECKBOXES = {
    { key = "shown", label = "Show bar" },
    { key = "locked", label = "Lock bar" },
    { key = "vertical", label = "Vertical bar" },
    { key = "showKeybinds", label = "Show keybinds on buttons" },
    { key = "alwaysShow", label = "Always show in raids" },
    { key = "glow", label = "Glow missing consumes in raids" },
    { key = "skipMainHand", label = "Ignore main hand for weapon buffs (Windfury)" },
}

local CHECKBOX_TEMPLATES = { "UICheckButtonTemplate", "InterfaceOptionsCheckButtonTemplate" }

local function CreateCheckbox(parent)
    for _, template in ipairs(CHECKBOX_TEMPLATES) do
        local ok, cb = pcall(CreateFrame, "CheckButton", nil, parent, template)
        if ok and cb then return cb end
    end
    return CreateFrame("CheckButton", nil, parent)
end

function Options:Create()
    local panel = CreateFrame("Frame", "BuffCheck3OptionsPanel", nil, "BackdropTemplate")
    self.panel = panel
    self.checkboxes = {}

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("BuffCheck3")

    local prev = title
    for i, opt in ipairs(CHECKBOXES) do
        local cb = CreateCheckbox(panel)
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", i == 1 and -2 or 0, i == 1 and -12 or -2)
        local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        label:SetText(opt.label)
        cb:SetScript("OnClick", function(button)
            ns:SetOption(opt.key, button:GetChecked() and true or false)
        end)
        self.checkboxes[opt.key] = cb
        prev = cb
    end

    local update = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    update:SetSize(160, 22)
    update:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 2, -16)
    update:SetText("Choose consumes...")
    update:SetScript("OnClick", function() ns.ConsumeList:Show() end)

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", update, "BOTTOMLEFT", 0, -16)
    help:SetJustifyH("LEFT")
    help:SetText("Keybinds: Key Bindings > AddOns > BuffCheck3.\n" ..
        "Resize: /bc resize <25-400>. Reset position: /bc reset.")

    panel:SetScript("OnShow", function() Options:Refresh() end)

    self.open = Compat.RegisterOptionsPanel(panel, "BuffCheck3")
    if not self.open then
        -- no settings UI available: use the panel as a standalone window
        panel:SetParent(UIParent)
        panel:SetSize(360, 320)
        panel:SetPoint("CENTER")
        panel:SetFrameStrata("DIALOG")
        panel:SetBackdrop(ns.Data.DIALOG_BACKDROP)
        panel:EnableMouse(true)
        local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -6, -6)
        panel:Hide()
        self.open = function() panel:Show() end
    end
end

function Options:Refresh()
    for key, cb in pairs(self.checkboxes) do
        cb:SetChecked(ns.cfg[key] and true or false)
    end
end

function Options:Open()
    if InCombatLockdown() then
        ns:Print("Options can't be opened in combat")
        return
    end
    self.open()
end
