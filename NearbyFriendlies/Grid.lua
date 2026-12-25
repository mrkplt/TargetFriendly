local addonName, ns = ...

local PULSE_SECONDS = 1
local MAX_CELLS, ROWS = 40, 5
local GAP = 2
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 120, 24
local MIN_WIDTH, MAX_WIDTH = 50, 260
local MIN_HEIGHT, MAX_HEIGHT = 14, 60
local HEADER_WIDTH, HEADER_HEIGHT = 154, 18
local GRIP_SIZE = 16
local DIM_ALPHA = 0.35
local WHITE = { r = 1, g = 1, b = 1 }
local GREY = { r = 0.5, g = 0.5, b = 0.5 }

local roster, cells = {}, {}
local cellWidth, cellHeight = DEFAULT_WIDTH, DEFAULT_HEIGHT
local resize -- set while the grip is being dragged

---------------------------------------------------------------------------
-- Header (drag handle)
---------------------------------------------------------------------------
local header = CreateFrame("Frame", "NearbyFriendliesFrame", UIParent)
header:SetSize(HEADER_WIDTH, HEADER_HEIGHT)
header:SetPoint("CENTER", -300, 0)
header:SetMovable(true)
header:SetClampedToScreen(true)
header:EnableMouse(true)
header:RegisterForDrag("LeftButton")

local headerFill = header:CreateTexture(nil, "BACKGROUND")
headerFill:SetAllPoints()
headerFill:SetColorTexture(0, 0, 0, 0.7)

local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
title:SetPoint("LEFT", 4, 0)

header:SetScript("OnDragStart", function(self)
    if not InCombatLockdown() then self:StartMoving() end
end)

local function StopDrag()
    header:StopMovingOrSizing()
    local point, _, relativePoint, x, y = header:GetPoint()
    NearbyFriendliesDB.position = { point, relativePoint, x, y }
end
header:SetScript("OnDragStop", StopDrag)

---------------------------------------------------------------------------
-- Cells
---------------------------------------------------------------------------
-- Target by name, not unit token: TargetUnit takes a name, and nameplate tokens do nothing there.
-- "First Surname", unquoted, is what Blizzard's own Target menu item uses. Clearing first means a
-- click on someone who has gone leaves no target, rather than the previous player still targeted.
local function TargetMacro(entry)
    return "/cleartarget\n/targetexact " .. entry.fullName
end

local function ShowTooltip(cell)
    if not cell.entry then return end
    GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
    GameTooltip:SetText(cell.entry.fullName)
    GameTooltip:Show()
end

local function CreateCell(index)
    local cell = CreateFrame("Button", "NearbyFriendliesCell" .. index, header, "SecureActionButtonTemplate")
    cell:RegisterForClicks("LeftButtonUp")
    cell:SetAttribute("useOnKeyDown", false) -- otherwise a CVar can make it ignore the release
    cell:SetAttribute("type", "macro")
    cell:SetScript("OnEnter", ShowTooltip)
    cell:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local fill = cell:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0.12, 0.12, 0.12, 0.85)
    cell:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    cell.label = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- Filling the cell lets a long name wrap when there is height for it, and cuts it off when not.
    cell.label:SetPoint("TOPLEFT", 3, -1)
    cell.label:SetPoint("BOTTOMRIGHT", -3, 1)
    cell.label:SetWordWrap(true)

    cell:Hide()
    return cell
end

for i = 1, MAX_CELLS do cells[i] = CreateCell(i) end

local function RenderCell(cell, entry)
    cell.entry = entry
    cell:SetAttribute("macrotext", entry and TargetMacro(entry) or nil)
    cell:SetShown(entry ~= nil)
    if entry then cell.label:SetText(entry.fullName) end
end

---------------------------------------------------------------------------
-- Cell size and the resize grip
---------------------------------------------------------------------------
local grip = CreateFrame("Button", "NearbyFriendliesGrip", header)
grip:SetSize(GRIP_SIZE, GRIP_SIZE)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

-- Columns and rows in use; at least one of each so the grip always has a corner to sit on.
local function UsedGrid()
    return math.max(1, math.ceil(#roster / ROWS)), math.max(1, math.min(#roster, ROWS))
end

local function PlaceGrip()
    local columns, rows = UsedGrid()
    grip:ClearAllPoints()
    grip:SetPoint("TOPLEFT", header, "BOTTOMLEFT",
        columns * (cellWidth + GAP), -rows * (cellHeight + GAP))
end

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

-- Not allowed in combat: the cells are secure buttons.
local function SetCellSize(width, height)
    cellWidth = Clamp(width, MIN_WIDTH, MAX_WIDTH)
    cellHeight = Clamp(height, MIN_HEIGHT, MAX_HEIGHT)
    for i, cell in ipairs(cells) do
        local column, row = math.floor((i - 1) / ROWS), (i - 1) % ROWS
        cell:ClearAllPoints()
        cell:SetSize(cellWidth, cellHeight)
        cell:SetPoint("TOPLEFT", header, "BOTTOMLEFT",
            column * (cellWidth + GAP), -GAP - row * (cellHeight + GAP))
    end
    PlaceGrip()
end

local function CursorPosition()
    local x, y = GetCursorPosition()
    local scale = header:GetEffectiveScale()
    return x / scale, y / scale
end

-- Sharing the movement between the columns and rows in use keeps the corner under the cursor.
local function DragGrip()
    local x, y = CursorPosition()
    SetCellSize(resize.width + (x - resize.x) / resize.columns,
        resize.height + (resize.y - y) / resize.rows)
end

local function StopResize()
    if not resize then return end
    resize = nil
    grip:SetScript("OnUpdate", nil)
    NearbyFriendliesDB.cellWidth, NearbyFriendliesDB.cellHeight = cellWidth, cellHeight
end

grip:SetScript("OnMouseDown", function()
    if InCombatLockdown() then return end
    local x, y = CursorPosition()
    local columns, rows = UsedGrid()
    resize = { x = x, y = y, columns = columns, rows = rows, width = cellWidth, height = cellHeight }
    grip:SetScript("OnUpdate", DragGrip)
end)
grip:SetScript("OnMouseUp", StopResize)
grip:SetScript("OnHide", StopResize)

---------------------------------------------------------------------------
-- Pulse
---------------------------------------------------------------------------
-- Alpha and text colour may change in combat, so this keeps running there.
-- Out of blessing range or line of sight: dimmed. No longer nearby (only seen in combat, when the cell can't be
-- removed): dimmed with grey text.
local function UpdateLook(scanned)
    local units = {}
    for _, entry in ipairs(scanned) do units[entry.guid] = entry.unit end

    for _, cell in ipairs(cells) do
        local entry = cell.entry
        if entry then
            local unit = units[entry.guid]
            local color = not unit and GREY or entry.class and RAID_CLASS_COLORS[entry.class] or WHITE
            local dim = not unit or ns.InBlessingRange(unit) == false or ns.InLineOfSight(unit) == false
            cell.label:SetTextColor(color.r, color.g, color.b)
            cell:SetAlpha(dim and DIM_ALPHA or 1)
        end
    end
end

local function Pulse()
    local scanned = ns.ScanNearby()
    -- Secure buttons cannot be shown, hidden or reassigned in combat, so the list freezes.
    if InCombatLockdown() then
        title:SetText("Nearby (combat)")
        UpdateLook(scanned)
        return
    end

    -- Hold the list still during a resize, so the corner stays under the cursor.
    if resize then return UpdateLook(scanned) end

    local unblessed = {}
    for _, entry in ipairs(scanned) do
        if not ns.HasMyBlessing(entry.unit, entry.guid) then unblessed[#unblessed + 1] = entry end
    end

    roster = ns.MergeRoster(roster, unblessed, MAX_CELLS)
    for i, cell in ipairs(cells) do RenderCell(cell, roster[i]) end
    PlaceGrip()
    UpdateLook(scanned)

    if C_CVar.GetCVar("nameplateShowFriendlyPlayers") == "0" then
        title:SetText("Friendly nameplates off")
    else
        title:SetText("To bless: " .. #roster)
    end
end

-- Drop a player the moment your blessing lands instead of waiting for the next pulse.
local function OnAuraChanged(unit)
    unit = ns.Readable(unit)
    if not unit or InCombatLockdown() then return end
    local guid = ns.UnitId(unit)
    if not guid then return end
    for _, entry in ipairs(roster) do
        if entry.guid == guid then
            if ns.HasMyBlessing(unit, guid) then Pulse() end
            return
        end
    end
end

---------------------------------------------------------------------------
-- On / off
---------------------------------------------------------------------------
local EVENTS = {
    "PLAYER_REGEN_DISABLED", -- fires just before lockdown: last chance to update
    "PLAYER_REGEN_ENABLED",
    "UNIT_AURA",
}
local ticker -- exists only while the list is on

function ns.IsEnabled()
    return ticker ~= nil
end

-- Off means idle: no timer and no events, not just hidden. Not allowed in combat.
local function SetEnabled(enabled)
    if ticker then ticker:Cancel() end
    ticker = enabled and C_Timer.NewTicker(PULSE_SECONDS, Pulse) or nil
    for _, event in ipairs(EVENTS) do
        if enabled then header:RegisterEvent(event) else header:UnregisterEvent(event) end
    end
    NearbyFriendliesDB.hidden = not enabled
    header:SetShown(enabled)
    ns.OnEnabledChanged(enabled)
    if enabled then Pulse() end
end

function ns.Toggle()
    if InCombatLockdown() then
        print("Nearby Friendlies: can't turn the list on or off in combat.")
        return
    end
    SetEnabled(not ns.IsEnabled())
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------
header:RegisterEvent("ADDON_LOADED")
header:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        NearbyFriendliesDB = NearbyFriendliesDB or {}
        local p = NearbyFriendliesDB.position
        if p then
            self:ClearAllPoints()
            self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        end
        SetCellSize(NearbyFriendliesDB.cellWidth or DEFAULT_WIDTH, NearbyFriendliesDB.cellHeight or DEFAULT_HEIGHT)
        SetEnabled(not NearbyFriendliesDB.hidden)
        return
    end
    if event == "UNIT_AURA" then return OnAuraChanged(arg) end
    if event == "PLAYER_REGEN_DISABLED" then
        self:StopMovingOrSizing()
        StopResize()
    end
    Pulse()
end)

SLASH_NEARBYFRIENDLIES1 = "/nearby"
SlashCmdList.NEARBYFRIENDLIES = ns.Toggle
