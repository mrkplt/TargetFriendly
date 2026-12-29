-- Run from the repo root: lua tests/run.lua
-- Loads the real addon files against a small fake of the WoW API.
local units, combat, cvar, tick = {}, false, "1", nil
local SECRET = {}
local frames, onEvent = {}, nil
local function noop() end
local function widget(name)
    local w = { events = {}, attrs = {}, scripts = {}, shown = true, alpha = 1 }
    local function guard() assert(not combat, "protected call in combat: " .. tostring(name)) end
    local m = {
        SetAttribute = function(s, k, v) guard(); s.attrs[k] = v end,
        SetShown = function(s, v) guard(); s.shown = v end,
        Hide = function(s) guard(); s.shown = false end,
        IsShown = function(s) return s.shown end,
        SetSize = function(s, w, h) guard(); s.w, s.h = w, h end,
        SetPoint = function(s, ...) guard(); s.point = { ... } end,
        GetEffectiveScale = function() return 0.5 end,
        SetAlpha = function(s, a) s.alpha = a end,
        RegisterEvent = function(s, e) s.events[e] = true end,
        UnregisterEvent = function(s, e) s.events[e] = nil end,
        SetDesaturated = function(s, v) s.gray = v end,
        GetWidth = function() return 198 end,
        GetHeight = function() return 198 end,
        GetCenter = function() return 100, 100 end,
        IsOwned = function() return false end,
        SetTextColor = function(s, r, g, b) s.color = r .. "," .. g .. "," .. b end,
        SetText = function(s, t) s.text = t end,
        SetScript = function(s, k, f) s.scripts[k] = f end,
        CreateTexture = function() return widget() end,
        CreateFontString = function() return widget() end,
    }
    return setmetatable(w, { __index = function(_, k) return m[k] or (k:match("^%u") and noop) or nil end })
end
function CreateFrame(_, name) frames[name] = widget(name); return frames[name] end
function InCombatLockdown() return combat end
function issecretvalue(v) return v == SECRET end
local function u(t) return units[t] end
function UnitExists(t) return u(t) ~= nil end
function UnitIsPlayer(t) return not u(t).npc end
function UnitIsFriend(_, t) return not u(t).enemy end
function UnitIsVisible(t) return not u(t).far end
function UnitGUID(t) return u(t) and u(t).guid end
function UnitName(t) return u(t).name, u(t).surname or "" end
function UnitClass() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = 0, g = 1, b = 1 } }
local plateCVars = { nameplateOccludedAlphaMult = "0.4", nameplateMinAlpha = "0.6", nameplateMaxAlpha = "1",
    nameplateNotSelectedAlpha = "-1" }
C_CVar = { GetCVar = function(name) return plateCVars[name] or cvar end }
C_NamePlate = { GetNamePlateForUnit = function(t)
    assert(not t:find("^party") and not t:find("^raid"), "Raid<n>/Party<n> unit tokens are not allowed for this call.")
    local alpha = units[t].plateAlpha
    return alpha and { GetAlpha = function() return alpha end }
end }
C_Timer = { NewTicker = function(_, f)
    tick = f
    return { Cancel = function() tick = nil end }
end }
C_Spell = {
    GetSpellName = function(id)
        return ({ [19740] = "Blessing of Might", [25898] = "Greater Blessing of Kings" })[id]
    end,
    IsSpellInRange = function(spell, t)
        if byNameOnly and spell == 19740 then return nil end
        return u(t).range
    end,
}
SlashCmdList = {}
Minimap, GameTooltip = widget(), widget()
math.atan2 = math.atan2 or math.atan -- gone from newer Lua; the game has it
local cx, cy = 0, 0
function GetCursorPosition() return cx, cy end
local now, auraMode = 100, "open"
function GetTime() return now end
C_Secrets = { ShouldAurasBeSecret = function() return auraMode == "secret" end }
C_UnitAuras = { GetAuraDataByIndex = function(t, i, filter)
    assert(auraMode ~= "error", "aura access denied")
    assert(filter == "HELPFUL|PLAYER") -- fake units' buffs are the ones you cast
    return (u(t).buffs or {})[i]
end }
local ns = {}
for _, f in ipairs({ "Roster", "Scan", "Grid", "MinimapButton" }) do
    assert(loadfile("NearbyFriendlies/" .. f .. ".lua"))("NearbyFriendlies", ns)
end
local header = frames.NearbyFriendliesFrame
header.scripts.OnEvent(header, "ADDON_LOADED", "NearbyFriendlies")

local function P(n, extra) local t = extra or {}; t.guid = "Player-" .. n; t.name = n; return t end
local function list()
    local out = {}
    for i = 1, 40 do local c = frames["NearbyFriendliesCell" .. i]; if c.shown then out[#out + 1] = c.entry.name end end
    return table.concat(out, " ")
end
local function eq(a, b, what) assert(a == b, what .. ": expected [" .. tostring(b) .. "] got [" .. tostring(a) .. "]"); print("ok  " .. what) end
local cell = function(i) return frames["NearbyFriendliesCell" .. i] end

units = { player = P "Me", nameplate1 = P "Ann", nameplate2 = P("Bob", { surname = "Stone" }), nameplate3 = P "Cid",
    nameplate4 = P("Orc", { enemy = true }), nameplate5 = P("Guard", { npc = true }), nameplate6 = P "Me",
    nameplate7 = { guid = SECRET, name = SECRET } }
tick(); eq(list(), "Ann Bob Cid", "lists only other friendly players")
eq(cell(2).label.text, "Bob Stone", "cell shows full name")
units.nameplate1, units.nameplate3 = units.nameplate3, units.nameplate1
tick(); eq(list(), "Ann Bob Cid", "order survives token reshuffle")
eq(cell(2).attrs.type, "macro", "cells run a macro")
eq(cell(2).attrs.macrotext, "/cleartarget\n/targetexact Bob Stone", "targets by unquoted full name")
eq(cell(1).attrs.macrotext, "/cleartarget\n/targetexact Ann", "no trailing space without a surname")
units.party1 = P "Bob"; units.party2 = P "Eve"; units.raid1 = units.party1
tick(); eq(list(), "Ann Bob Cid", "group members are listed only through their nameplates")
units.party1, units.party2, units.raid1 = nil, nil, nil
units.nameplate2 = nil; units.nameplate8 = P "Dee"
tick(); eq(list(), "Ann Cid Dee", "leaver's gap closes, newcomer appended")
units.nameplate2 = P "Bob"
tick(); eq(list(), "Ann Cid Dee Bob", "returning player goes last")
units.nameplate1 = nil
tick(); combat = true
local goneName = cell(1).entry.name
for t, x in pairs(units) do if x.name == goneName then units[t] = P "Zed" end end
local before = list(); tick()
eq(list(), before, "frozen in combat without protected calls")
eq(cell(1).alpha, 0.35, "stale cell dims in combat"); eq(cell(1).label.color, "0.5,0.5,0.5", "stale cell goes grey")
eq(cell(2).alpha, 1, "valid cell with unknown range stays lit")
local second = units[cell(2).entry.unit]
second.range = false; tick(); eq(cell(2).alpha, 0.35, "out of range dims, even in combat")
eq(cell(2).label.color, "0,1,1", "out of range keeps class colour")
second.range = true; tick(); eq(cell(2).alpha, 1, "back in range lights up")
second.range = SECRET; tick(); eq(cell(2).alpha, 1, "unreadable range stays lit")
byNameOnly = true; second.range = false; tick(); eq(cell(2).alpha, 0.35, "falls back to spell name")
eq(list(), before, "dimming never changes the list")
byNameOnly = false; second.range = nil
combat = false; header.scripts.OnEvent(header, "PLAYER_REGEN_ENABLED")
assert(not list():find(goneName) and list():find("Zed")); eq(cell(1).alpha, 1, "catches up after combat")
units = { player = P "Me" }
for i = 1, 40 do units["nameplate" .. i] = P("N" .. i) end
tick(); eq(select(2, list():gsub("%S+", "")), 40, "all 40 cells fill")
eq(#ns.MergeRoster({}, { P "A", P "B", P "C" }, 2), 2, "list is capped at the limit")
local grip = frames.NearbyFriendliesGrip
units = { player = P "Me" }
for i = 1, 10 do units["nameplate" .. i] = P("N" .. i) end
tick(); eq(cell(1).w .. "x" .. cell(1).h, "120x24", "default cell size")
grip.scripts.OnMouseDown(grip)
cx, cy = 20, -25 -- 40 right and 50 down at scale 0.5, over 2 columns and 5 rows
grip.scripts.OnUpdate(grip); eq(cell(40).w .. "x" .. cell(40).h, "140.0x34.0", "grip resizes every cell")
units.nameplate11 = P "N11"; tick(); eq(cell(11).shown, false, "list holds still while resizing")
combat = false; header.scripts.OnEvent(header, "PLAYER_REGEN_DISABLED")
eq(grip.scripts.OnUpdate, nil, "entering combat ends the resize")
eq(NearbyFriendliesDB.cellWidth, 140.0, "size is saved"); eq(cell(11).shown, true, "list resumes")
combat = true; grip.scripts.OnMouseDown(grip); eq(grip.scripts.OnUpdate, nil, "no resizing in combat"); combat = false
grip.scripts.OnMouseDown(grip); cx, cy = -9999, 9999; grip.scripts.OnUpdate(grip); grip.scripts.OnMouseUp(grip)
eq(cell(1).w .. "x" .. cell(1).h, "50x14", "size has a lower limit")

local function aura(unit) header.scripts.OnEvent(header, "UNIT_AURA", unit) end
local function buff(name, ends) return { name = name, expirationTime = ends } end
units = { player = P "Me", nameplate1 = P "Ann", nameplate2 = P "Bob", nameplate3 = P "Cid" }
tick(); eq(list(), "Ann Bob Cid", "nobody blessed yet")
units.target = units.nameplate1
units.nameplate1.buffs = { buff("Devotion Aura", 0) }
aura("target"); eq(list(), "Ann Bob Cid", "other buffs of yours don't count")
units.nameplate1.buffs[2] = buff("Blessing of Might", 400)
aura("target"); eq(list(), "Bob Cid", "blessing removes at once, without a pulse")
tick(); eq(list(), "Bob Cid", "stays excluded on pulses")
units.nameplate3.buffs = { buff("Greater Blessing of Kings", 900) }
tick(); eq(list(), "Bob", "greater blessings count")
auraMode = "secret"; tick(); eq(list(), "Bob", "remembered while auras are secret")
auraMode = "error"; tick(); eq(list(), "Bob", "remembered while aura access errors")
now = 500; tick(); eq(list(), "Bob Ann", "memory runs out with the blessing")
auraMode = "open"; units.nameplate1.buffs = nil; units.nameplate3.buffs = nil
tick(); eq(list(), "Bob Ann Cid", "returns at the end once the blessing is gone")
combat = true; units.nameplate2.buffs = { buff("Blessing of Might", 900) }
aura("nameplate2"); aura(SECRET); tick(); eq(list(), "Bob Ann Cid", "combat keeps the list frozen")
combat = false; header.scripts.OnEvent(header, "PLAYER_REGEN_ENABLED"); eq(list(), "Ann Cid", "removed when combat ends")

units = { player = P "Me", nameplate1 = P "Ann" }
local function alphaWith(plateAlpha) units.nameplate1.plateAlpha = plateAlpha; tick(); return cell(1).alpha end
eq(alphaWith(1), 1, "plain view is bright")
eq(alphaWith(0.6), 1, "distance fade alone is not mistaken for line of sight")
eq(alphaWith(0.4), 0.35, "occluded nearby player dims")
eq(alphaWith(0.24), 0.35, "occluded distant player dims")
eq(alphaWith(SECRET), 1, "unreadable plate alpha stays bright")
eq(alphaWith(nil), 1, "no nameplate stays bright")
combat = true; eq(alphaWith(0.4), 0.35, "line of sight dims in combat"); combat = false
plateCVars.nameplateOccludedAlphaMult = "1"; eq(alphaWith(0.6), 1, "disabled occlusion fade never dims")
plateCVars.nameplateOccludedAlphaMult = "0.4"
cvar = "0"; tick(); eq(header.shown, true, "nameplates-off path runs")

local bubble = frames.NearbyFriendliesMinimapButton
bubble.scripts.OnEvent(bubble, "PLAYER_LOGIN")
eq(header.events.UNIT_AURA, true, "events registered while on")
bubble.scripts.OnClick(bubble)
eq(header.shown, false, "bubble hides the list"); eq(tick, nil, "polling stops while off")
eq(header.events.UNIT_AURA, nil, "events dropped while off"); eq(NearbyFriendliesDB.hidden, true, "off is saved")
units = { player = P "Me", nameplate1 = P "Ann" }
bubble.scripts.OnClick(bubble)
eq(header.shown, true, "bubble shows the list"); eq(list(), "Ann", "list fills at once"); assert(tick)
combat = true; local realPrint = print; print = noop; bubble.scripts.OnClick(bubble); print = realPrint
eq(header.shown, true, "bubble does nothing in combat"); combat = false
SlashCmdList.NEARBYFRIENDLIES(""); eq(tick, nil, "slash command does the same"); SlashCmdList.NEARBYFRIENDLIES("")
bubble.scripts.OnDragStart(bubble); cx, cy = 50, 100; bubble.scripts.OnUpdate(bubble); bubble.scripts.OnDragStop(bubble)
eq(math.floor(NearbyFriendliesDB.minimapAngle + 0.5), 90, "dragging to the top saves the angle")
print("all passed")
