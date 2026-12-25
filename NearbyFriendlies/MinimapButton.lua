-- Minimap button: click turns the list (and its polling) on or off, drag moves it around the rim.
local _, ns = ...

local ICON = "Interface\\Icons\\Spell_Holy_FistOfJustice" -- keep in step with IconTexture in the .toc
local DEFAULT_ANGLE = 200 -- degrees anticlockwise from the right
local RIM = 5             -- how far outside the minimap's edge the centre sits

local button = CreateFrame("Button", "NearbyFriendliesMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local background = button:CreateTexture(nil, "BACKGROUND")
background:SetSize(20, 20)
background:SetPoint("TOPLEFT", 7, -5)
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetSize(17, 17)
icon:SetPoint("TOPLEFT", 7, -6)
icon:SetTexture(ICON)
icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function Place(angle)
    local radians = math.rad(angle)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(radians) * (Minimap:GetWidth() / 2 + RIM),
        math.sin(radians) * (Minimap:GetHeight() / 2 + RIM))
end

local function FollowCursor()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    local centerX, centerY = Minimap:GetCenter()
    local angle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
    NearbyFriendliesDB.minimapAngle = angle
    Place(angle)
end

local function ShowTooltip()
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Nearby Friendlies")
    GameTooltip:AddLine(ns.IsEnabled() and "On - click to turn off" or "Off - click to turn on", 1, 1, 1)
    GameTooltip:AddLine("Drag to move this button", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

-- Called by the grid whenever it is turned on or off, by whatever means.
function ns.OnEnabledChanged(enabled)
    icon:SetDesaturated(not enabled)
    if GameTooltip:IsOwned(button) then ShowTooltip() end
end

button:SetScript("OnClick", ns.Toggle)
button:SetScript("OnEnter", ShowTooltip)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)
button:SetScript("OnDragStart", function()
    GameTooltip:Hide()
    button:SetScript("OnUpdate", FollowCursor)
end)
button:SetScript("OnDragStop", function() button:SetScript("OnUpdate", nil) end)

button:RegisterEvent("PLAYER_LOGIN") -- saved settings are ready by now
button:SetScript("OnEvent", function() Place(NearbyFriendliesDB.minimapAngle or DEFAULT_ANGLE) end)
