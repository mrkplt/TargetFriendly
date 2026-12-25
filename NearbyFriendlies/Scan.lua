-- Finds friendly players through the game's unit tokens. There is no "list nearby players"
-- API: strangers are only reachable through their nameplates.
local _, ns = ...

-- The Forever client can hand addons unreadable "secret" values; comparing one is an error.
local issecret = issecretvalue or function() return false end

local function Readable(value)
    if issecret(value) then return nil end
    return value
end
ns.Readable = Readable

-- Group tokens come first because, unlike nameplate tokens, they survive the plate disappearing.
local tokens = {}
for i = 1, 4 do tokens[#tokens + 1] = "party" .. i end
for i = 1, 40 do tokens[#tokens + 1] = "raid" .. i end
for i = 1, 40 do tokens[#tokens + 1] = "nameplate" .. i end

function ns.UnitId(unit)
    return Readable(UnitGUID(unit))
end

local function IsNearbyFriendly(unit)
    return Readable(UnitExists(unit))
        and Readable(UnitIsPlayer(unit))
        and Readable(UnitIsFriend("player", unit))
        and Readable(UnitIsVisible(unit))
end

function ns.ScanNearby()
    local found, seen = {}, {}
    local me = ns.UnitId("player")
    for _, unit in ipairs(tokens) do
        if IsNearbyFriendly(unit) then
            local guid = ns.UnitId(unit)
            -- On Forever the second return is the surname, not the realm.
            local name, surname = UnitName(unit)
            name, surname = Readable(name), Readable(surname)
            if guid and name and guid ~= me and not seen[guid] then
                seen[guid] = true
                local _, class = UnitClass(unit)
                found[#found + 1] = {
                    guid = guid,
                    unit = unit,
                    name = name,
                    fullName = (surname and surname ~= "") and (name .. " " .. surname) or name,
                    class = Readable(class),
                }
            end
        end
    end
    return found
end

-- Any rank gives the range; rank 1 is the one every paladin has. The name is a fallback in case the
-- client only accepts the highest known rank.
local BLESSING_OF_MIGHT = 19740

-- true / false, or nil when the game can't or won't say.
function ns.InBlessingRange(unit)
    local inRange = Readable(C_Spell.IsSpellInRange(BLESSING_OF_MIGHT, unit))
    if inRange == nil then
        local name = Readable(C_Spell.GetSpellName(BLESSING_OF_MIGHT))
        if name then inRange = Readable(C_Spell.IsSpellInRange(name, unit)) end
    end
    return inRange
end

---------------------------------------------------------------------------
-- Line of sight
---------------------------------------------------------------------------
-- Addons can't ask for line of sight, but the game multiplies a nameplate's alpha by
-- nameplateOccludedAlphaMult when its owner is behind something. Distance fades plates too, only
-- never below nameplateMinAlpha, so anything well under that floor is occluded.
-- Returns the cutoff, or nil when the settings leave no gap between the two.
local function OccludedBelow()
    local function Setting(name) return tonumber(Readable(C_CVar.GetCVar(name))) end
    local multiplier = Setting("nameplateOccludedAlphaMult")
    local low, high = Setting("nameplateMinAlpha"), Setting("nameplateMaxAlpha")
    if not (multiplier and low and high) then return nil end

    local others = Setting("nameplateNotSelectedAlpha") -- negative means unused
    if others and others >= 0 then low = math.min(low, others) end
    local brightestOccluded = high * multiplier
    if brightestOccluded >= low then return nil end
    return (brightestOccluded + low) / 2
end

-- true / false, or nil when it can't be told (no nameplate, unreadable alpha, unusual settings).
function ns.InLineOfSight(unit)
    local cutoff = OccludedBelow()
    local plate = cutoff and C_NamePlate.GetNamePlateForUnit(unit)
    local alpha = plate and Readable(plate:GetAlpha())
    if not alpha then return nil end
    return alpha >= cutoff
end

---------------------------------------------------------------------------
-- Your blessings
---------------------------------------------------------------------------
-- One rank of each; auras are matched by name, which every rank shares.
local BLESSING_SPELLS = {
    19740, 25782, -- Might, Greater Might
    19742, 25894, -- Wisdom, Greater Wisdom
    20217, 25898, -- Kings, Greater Kings
    1038, 25895,  -- Salvation, Greater Salvation
    19977, 25890, -- Light, Greater Light
    1044, 1022, 6940, -- Freedom, Protection, Sacrifice
}

local blessingNames
local function IsBlessing(name)
    if not blessingNames then
        blessingNames = {}
        for _, id in ipairs(BLESSING_SPELLS) do
            local spell = C_Spell.GetSpellName(id)
            if spell then blessingNames[spell] = true end
        end
    end
    return blessingNames[name]
end

-- When your longest-lasting blessing on the unit ends, 0 without one, or nil while the game hides auras
-- (combat, encounters, PvP matches).
local function ReadBlessingEnd(unit)
    if C_Secrets and C_Secrets.ShouldAurasBeSecret() then return nil end
    local latest = 0
    for i = 1, 40 do
        -- PLAYER limits this to auras you cast. The call raises an error while auras are off limits.
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL|PLAYER")
        if not ok or issecret(aura) then return nil end
        if not aura then break end
        local name, ends = aura.name, aura.expirationTime
        if issecret(name) or issecret(ends) then return nil end
        if IsBlessing(name) then
            latest = math.max(latest, ends == 0 and math.huge or ends) -- 0 means it never expires
        end
    end
    return latest
end

local blessingEnds = {} -- guid -> last known end time, relied on while auras are hidden

function ns.HasMyBlessing(unit, guid)
    local ends = ReadBlessingEnd(unit)
    if ends then blessingEnds[guid] = ends > 0 and ends or nil end
    return (blessingEnds[guid] or 0) > GetTime()
end
