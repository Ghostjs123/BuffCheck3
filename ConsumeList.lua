-- ConsumeList.lua
-- "/bc update": pick which consumes from your bags appear on the bar.

local _, ns = ...
local Compat, Data = ns.Compat, ns.Data

local ConsumeList = {}
ns.ConsumeList = ConsumeList

local ROWS = 14
local ROW_HEIGHT = 24
local COLUMN_WIDTH = 210

local function RowOnEnter(row)
    row.highlight:Show()
    if row.itemID then
        GameTooltip:SetOwner(row, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetItemByID(row.itemID)
        GameTooltip:Show()
    end
end

local function RowOnLeave(row)
    row.highlight:Hide()
    GameTooltip:Hide()
end

local function CreateColumn(parent, title, emptyText, x, onClick)
    local col = CreateFrame("Frame", nil, parent)
    col:SetPoint("TOPLEFT", x, -16)
    col:SetSize(COLUMN_WIDTH, 30 + ROWS * ROW_HEIGHT)
    col.offset = 0
    col.items = {}

    col.title = col:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    col.title:SetPoint("TOPLEFT")
    col.title:SetText(title)

    col.empty = col:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    col.empty:SetPoint("TOPLEFT", 0, -26)
    col.empty:SetWidth(COLUMN_WIDTH)
    col.empty:SetJustifyH("LEFT")
    col.empty:SetText(emptyText)

    col.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, col)
        row:SetSize(COLUMN_WIDTH, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -22 - ROW_HEIGHT * (i - 1))
        row:RegisterForClicks("LeftButtonUp")

        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT")

        row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.text:SetPoint("RIGHT")
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)

        row.highlight = row:CreateTexture(nil, "BACKGROUND")
        row.highlight:SetAllPoints()
        row.highlight:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
        row.highlight:SetBlendMode("ADD")
        row.highlight:Hide()

        row:SetScript("OnEnter", RowOnEnter)
        row:SetScript("OnLeave", RowOnLeave)
        row:SetScript("OnClick", function(self)
            if self.itemID then onClick(self.itemID) end
        end)
        col.rows[i] = row
    end

    col:EnableMouseWheel(true)
    col:SetScript("OnMouseWheel", function(self, delta)
        local maxOffset = math.max(0, #self.items - ROWS)
        self.offset = math.min(maxOffset, math.max(0, self.offset - delta * 3))
        ConsumeList:RenderColumn(self)
    end)
    return col
end

function ConsumeList:RenderColumn(col)
    local maxOffset = math.max(0, #col.items - ROWS)
    if col.offset > maxOffset then col.offset = maxOffset end
    for i, row in ipairs(col.rows) do
        local itemID = col.items[i + col.offset]
        row.itemID = itemID
        if itemID then
            local name, _, quality = Compat.GetItemNameLinkQuality(itemID)
            row.icon:SetTexture(Compat.GetItemIcon(itemID))
            row.text:SetText(name or ("item:" .. itemID))
            row.text:SetTextColor(Compat.GetItemQualityColor(quality))
            row:Show()
        else
            row:Hide()
        end
    end
    col.empty:SetShown(#col.items == 0)
    if #col.items > ROWS then
        col.title:SetText(("%s (%d-%d of %d)"):format(col.baseTitle, col.offset + 1,
            math.min(col.offset + ROWS, #col.items), #col.items))
    else
        col.title:SetText(col.baseTitle)
    end
end

local function MoveUp(itemID)
    local list = ns.db.consumes
    for i = 2, #list do
        if list[i] == itemID then
            list[i - 1], list[i] = list[i], list[i - 1]
            ns:QueueRefresh()
            return
        end
    end
end

function ConsumeList:Build()
    local f = CreateFrame("Frame", "BuffCheck3ConsumeList", UIParent, "BackdropTemplate")
    f:SetSize(32 + COLUMN_WIDTH * 2 + 20, 60 + ROWS * ROW_HEIGHT + 20)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop(Data.DIALOG_BACKDROP)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName()) -- close with Escape

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    self.available = CreateColumn(f, "Available", "No more consumes to add", 18, function(itemID)
        ns:AddConsume(itemID)
        ConsumeList:Update()
    end)
    self.available.baseTitle = "Available"

    self.added = CreateColumn(f, "Added", "Click a consume to add it to the bar", 18 + COLUMN_WIDTH + 20, function(itemID)
        if IsShiftKeyDown() then
            MoveUp(itemID)
        else
            ns:RemoveConsume(itemID)
        end
        ConsumeList:Update()
    end)
    self.added.baseTitle = "Added"

    local hint = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOM", 0, 16)
    hint:SetText("Click to add or remove. Shift-click an added consume to move it up.")

    self.frame = f
end

function ConsumeList:Update()
    if not self.frame or not self.frame:IsShown() then return end

    local added, isAdded = {}, {}
    for _, itemID in ipairs(ns.db.consumes) do
        added[#added + 1] = itemID
        isAdded[itemID] = true
    end

    local available = {}
    for itemID in pairs(ns.bagCounts) do
        if not isAdded[itemID] then
            available[#available + 1] = itemID
        end
    end
    table.sort(available, function(a, b)
        return ns:GetItemName(a) < ns:GetItemName(b)
    end)

    self.added.items = added
    self.available.items = available
    self:RenderColumn(self.added)
    self:RenderColumn(self.available)
end

function ConsumeList:Show()
    if not self.frame then self:Build() end
    self.frame:Show()
    ns:ScanBags() -- calls Update
end

function ConsumeList:Hide()
    if self.frame then self.frame:Hide() end
end
