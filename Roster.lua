-- Who goes on the list, and in what order. Built out of combat only (WI:Refresh).
--
-- Listed: group members who can bring the group back after a wipe.
--   1. Those who can resurrect and have no Soulstone: Divine Intervention keeps
--      them alive through the wipe, then they resurrect everyone. Priests first,
--      then paladins, then shamans, then druids.
--   2. Those with a Soulstone: they come back on their own, so Divine
--      Intervention is better spent on someone else. Listed last (Options: can
--      be left out).
-- Within each part, people in range of Divine Intervention come before people
-- out of range, as far as the game says when the list is sorted. Out of combat
-- the list is sorted again when someone steps in or out of range, and one last
-- time as combat starts (WI:Resort).
-- Everyone else is left out: they can't bring anyone back, or are offline.
-- A shaman is marked for Reincarnation too, but stays in the first
-- part: whether it's off cooldown and they carry an Ankh can't be seen.
--
-- The same rules sort your real group (Build) and made-up ones (Pick, from
-- Debug.lua), so a test shows exactly what a real group would.

local _, ns = ...
local WI = ns

local Roster = {}
ns.Roster = Roster

-- By class: the resurrect spell, and the class's place in the order.
Roster.REZ = {
    PRIEST = { spell = 2006, order = 1 },    -- Resurrection
    PALADIN = { spell = 7328, order = 2 },   -- Redemption
    SHAMAN = { spell = 2008, order = 3 },    -- Ancestral Spirit
    DRUID = { spell = 437138, order = 4 },   -- Revive
}

-- The buff a Soulstone puts on someone (every rank has the same name).
Roster.SOULSTONE = 20707
-- A shaman's own resurrect.
Roster.REINCARNATION = 20608

-- The sorted list of your real group: { unit, name, class, rez,
-- soulstone, reincarnation, far, index }.
Roster.list = {}
-- The same entries by unit.
Roster.byUnit = {}

-- Every group member's unit right now ("party2", "raid7"): true.
local members = {}
-- What we last could read of each member's Soulstone, by their GUID. Kept when
-- the game hides buffs (secret), so the list still knows after the pull.
local soulstoned = {}

-- Whether unit is someone in your group (yourself not included).
function Roster.InGroup(unit)
    return members[unit] == true
end

-- Whether an answer from the game's range check (C_Spell.IsSpellInRange) means
-- out of range. A secret answer, or none, counts as in range: the row isn't
-- faded then either (Panel.lua).
function Roster.IsFar(near)
    return not issecretvalue(near) and near == false
end

-- Whether someone on the list (an entry, or a member about to be one) is out
-- of Divine Intervention's range right now. A made-up person's range is in
-- their sim (Debug.lua). Range is only ever asked about people on the list,
-- never about the rest of the group.
function Roster.FarNow(who)
    if who.sim then return who.sim.far end
    return Roster.IsFar(C_Spell.IsSpellInRange(WI.DI, who.unit))
end

-- Why a member isn't listed, or nil when they are. A member: { class,
-- online, soulstone } (Pick).
function Roster.LeftOut(m)
    if not m.online then return "offline" end
    if Roster.REZ[m.class] or m.soulstone then return nil end
    return "class"
end

-- The list's entry for a member who belongs on it.
local function entryFor(m)
    return {
        unit = m.unit,
        name = m.name,
        class = m.class,
        rez = Roster.REZ[m.class],
        soulstone = m.soulstone == true,
        reincarnation = m.class == "SHAMAN",
        far = Roster.FarNow(m),   -- out of range when the list was sorted
        index = m.index,
        sim = m.sim,   -- Debug.lua's made-up dead and out-of-range states
    }
end

-- Whether a comes before b: no Soulstone first, then in range first, then by
-- class, then by place in the group.
local function before(a, b)
    if a.soulstone ~= b.soulstone then return not a.soulstone end
    if a.far ~= b.far then return not a.far end
    local ao, bo = a.rez and a.rez.order or 9, b.rez and b.rez.order or 9
    if ao ~= bo then return ao < bo end
    return a.index < b.index
end

-- The sorted list from a group's members: { unit?, name, class,
-- online, soulstone, index }. People with a Soulstone are left out when the
-- options say so. Only those who make the list get an entry, and with it a
-- range check.
function Roster.Pick(group)
    local covered = WI.db.profile.covered
    local list = {}
    for _, m in ipairs(group) do
        if not Roster.LeftOut(m) and (covered or not m.soulstone) then list[#list + 1] = entryFor(m) end
    end
    table.sort(list, before)
    return list
end

-- Whether anyone on list from place `from` on stepped in or out of range since
-- the list was sorted.
function Roster.Moved(list, from)
    for i = from, #list do
        if Roster.FarNow(list[i]) ~= list[i].far then return true end
    end
    return false
end

-- The spells a person's marks show, left to right: their resurrect,
-- Reincarnation, a Soulstone.
function Roster.Marks(e)
    local marks = {}
    if e.rez then marks[#marks + 1] = e.rez.spell end
    if e.reincarnation then marks[#marks + 1] = Roster.REINCARNATION end
    if e.soulstone then marks[#marks + 1] = Roster.SOULSTONE end
    return marks
end

local soulstoneName   -- the buff's name in the player's language, read once

-- Whether unit has a Soulstone, and whether that changed since we last could
-- tell. When the game won't say (secret), the last answer we could read.
local function soulstoneOf(unit)
    soulstoneName = soulstoneName or C_Spell.GetSpellName(Roster.SOULSTONE)
    local aura = C_UnitAuras.GetAuraDataBySpellName(unit, soulstoneName, "HELPFUL")
    local guid = UnitGUID(unit)
    if issecretvalue(guid) then guid = nil end
    local last = guid and soulstoned[guid]
    if issecretvalue(aura) or not guid then return last == true, false end
    local now = aura ~= nil
    soulstoned[guid] = now
    return now, now ~= (last == true)
end

-- Reads a member's Soulstone again. True when it changed.
function Roster.UpdateSoulstone(unit)
    local now, changed = soulstoneOf(unit)
    local e = Roster.byUnit[unit]
    if e then e.soulstone = now end
    return changed
end

-- Every group member's unit, yourself left out.
local function eachUnit()
    local out = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local unit = "raid" .. i
            if not UnitIsUnit(unit, "player") then out[#out + 1] = unit end
        end
    else
        for i = 1, GetNumSubgroupMembers() do out[#out + 1] = "party" .. i end
    end
    return out
end

-- A member as the game shows them, or nil when it hides who they are (secret)
-- or it's not a player (a follower).
local function readMember(unit, index)
    local isPlayer, online = UnitIsPlayer(unit), UnitIsConnected(unit)
    local _, class = UnitClass(unit)
    if issecretvalue(isPlayer) or issecretvalue(online) or issecretvalue(class) then return nil end
    if not isPlayer then return nil end
    return {
        unit = unit,
        name = GetUnitName(unit, false),
        class = class,
        online = online,
        soulstone = (soulstoneOf(unit)),
        index = index,
    }
end

-- Builds Roster.list from your group. Out of combat only.
function Roster.Build()
    wipe(members)
    local group = {}
    for i, unit in ipairs(eachUnit()) do
        members[unit] = true
        group[#group + 1] = readMember(unit, i)
    end
    local list, byUnit = Roster.Pick(group), {}
    for _, e in ipairs(list) do byUnit[e.unit] = e end
    Roster.list, Roster.byUnit = list, byUnit
end
