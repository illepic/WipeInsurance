-- Made-up groups, to test the list in game without a real raid.
--   /wi debug 10        a made-up 10-person raid (also 5, 20, 40)
--   /wi debug 40 1234   the same made-up raid again, from its number
--   /wi debug nobody    a group where nobody can bring anyone back
--   /wi debug stones    every healer has a Soulstone
--   /wi debug status    the title line's next state (ready, cooldown, no Symbol, in combat)
--   /wi debug off       back to your real group
-- The made-up people go through the same rules as a real group (Roster.Pick):
-- classes, offline people, Soulstones. While the test runs, some of them die
-- and wander out of range now and then, so the fading and the skull can be
-- seen. Chat lists the order and who was left out.
-- Test rows never cast anything.

local ADDON, ns = ...
local WI = ns
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)

local Debug = {}
ns.Debug = Debug

-- The tests, in the order the options list them: their group size (you
-- included), what kind of group, and their name in the options.
Debug.TESTS = {
    { key = "5", size = 5, label = L["Party of 5"] },
    { key = "10", size = 10, label = L["Raid of 10"] },
    { key = "20", size = 20, label = L["Raid of 20"] },
    { key = "40", size = 40, label = L["Raid of 40"] },
    { key = "nobody", size = 10, kind = "nobody", label = L["Nobody can resurrect"] },
    { key = "stones", size = 10, kind = "stones", label = L["Every healer has a Soulstone"] },
}
local byKey = {}
for _, t in ipairs(Debug.TESTS) do byKey[t.key] = t end

-- How common each class is in a made-up group (out of 23).
local MIX = {
    WARRIOR = 4, ROGUE = 3, MAGE = 3, PRIEST = 3, HUNTER = 2,
    WARLOCK = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2,
}
local CLASS_ORDER = { "WARRIOR", "ROGUE", "MAGE", "PRIEST", "HUNTER", "WARLOCK", "PALADIN", "SHAMAN", "DRUID" }
local CANT_REZ = { "WARRIOR", "ROGUE", "MAGE", "HUNTER" }

-- The longest names WoW: Forever allows: 12 letters for the first name and 12
-- for the last. One of them is always on the first row of a test (one with an
-- accent, which names may have).
local LONGEST = { "Bartholomeus Wintermantle", "Maximilienne Wolfshammers", "Aurélianthea Stormwhisper" }

-- First and last names, as WoW: Forever characters have.
local NAMES = {
    "Aldreth Morrow", "Bramwyn Ashford", "Caelis Dunmere", "Dornic Hale", "Ellowyn Brightwater",
    "Faradel Quint", "Gorvash Ironhide", "Halric Venn", "Isolde Marrowind", "Jorvik Stonefield",
    "Kaelith Sunmantle", "Lunara Fenwick", "Mendrin Graves", "Nyssa Thornbury", "Orvald Kettering",
    "Pellan Rook", "Quillon Ashgrove", "Rhosyn Vale", "Sevrin Coldbrook", "Tovak Emberfall",
    "Ulfric Barrowmere", "Vaelin Cross", "Wenna Highmoor", "Xandor Pike", "Yselle Duskwhisper",
    "Zarek Holloway", "Ashra Wren", "Brannoc Deepdelve", "Cyrene Lockhart", "Dagny Frostmantle",
    "Eldrin Blackwood", "Fenna Ox", "Garrow Underbough", "Hesta Merriweather", "Ivor Lund",
    "Jessa Greycastle", "Korrin Thistlewhisker", "Lidda Moss", "Morvane Grimsby", "Nimue Starfallow",
}

local CHANCE_OFFLINE = 12   -- one in this many is offline
local CHANCE_FAR = 5        -- one in this many starts out of range
local STEP = 2.5            -- seconds between made-up deaths and moves

local test       -- the test running: one of TESTS, or nil
local number     -- its number (the same number makes the same group)
local list       -- its sorted list
local ticker     -- moves people now and then
local statusAt   -- the title line's state shown, 0 = the real one

-- A little random number maker of our own, so a number always makes the same group.
local state = 1
local function roll(n)
    state = (state * 16807) % 2147483647
    return state % n + 1
end

local function pickClass()
    local r = roll(23)
    for _, class in ipairs(CLASS_ORDER) do
        r = r - MIX[class]
        if r <= 0 then return class end
    end
end

-- The made-up members of a test: { name, class, online, soulstone, index, sim }.
local function makeGroup(t)
    local group = {}
    for i = 1, t.size - 1 do   -- you're the last one
        local class = t.kind == "nobody" and CANT_REZ[roll(#CANT_REZ)] or pickClass()
        group[i] = {
            name = NAMES[i],
            class = class,
            online = roll(CHANCE_OFFLINE) > 1,
            index = i,
            sim = { far = roll(CHANCE_FAR) == 1, dead = false },
        }
    end
    if t.kind == "stones" then
        for _, m in ipairs(group) do
            if ns.Roster.REZ[m.class] then m.soulstone = true end
        end
    elseif t.kind ~= "nobody" then
        -- Each warlock puts their Soulstone on someone.
        for _, m in ipairs(group) do
            if m.class == "WARLOCK" then group[roll(#group)].soulstone = true end
        end
    end
    return group
end

-- Chat: the list's order, and who was left out and why.
local function report(group)
    WI:Print(L["Test: %d people (number %d). %d listed:"]:format(test.size, number, #list))
    for i, e in ipairs(list) do
        local marks = ns.Roster.Marks(e)
        for n, spell in ipairs(marks) do marks[n] = C_Spell.GetSpellName(spell) end
        local name = ns.Look.ClassColor(e.class):WrapTextInColorCode(e.name)
        print(("  %d. %s: %s"):format(i, name, table.concat(marks, ", ")))
    end
    local why = { offline = 0, class = 0 }
    for _, m in ipairs(group) do
        local reason = ns.Roster.LeftOut(m)
        if reason then why[reason] = why[reason] + 1 end
    end
    WI:Print(L["Left out: %d offline, %d who can't resurrect."]:format(why.offline, why.class))
end

-- Some people die, come back, or move in and out of range.
local function step()
    for _, e in ipairs(list) do
        if roll(5) == 1 then e.sim.far = not e.sim.far end
        if roll(8) == 1 then e.sim.dead = not e.sim.dead end
    end
end

-- Starts a test. key: one of TESTS' keys. num: its number, or nil for a new one.
function Debug.Start(key, num)
    if not WI:OutOfCombat() then return end
    if not byKey[key] then
        WI:Print(L["/wi debug 5, 10, 20, 40, nobody, stones, status or off."])
        return
    end
    test = byKey[key]
    number = num or (GetServerTime() % 9999 + 1)
    state = number
    local group = makeGroup(test)
    list = ns.Roster.Pick(group)
    -- The longest name WoW: Forever allows always sits on the first row.
    if list[1] then list[1].name = LONGEST[roll(#LONGEST)] end
    if not ticker then ticker = WI:ScheduleRepeatingTimer(step, STEP) end
    statusAt = 0
    report(group)
    WI:Refresh()
end

-- A new group of the same size.
function Debug.Again()
    if test then Debug.Start(test.key) end
end

function Debug.Stop()
    if not WI:OutOfCombat() then return end
    test, list = nil, nil
    if ticker then WI:CancelTimer(ticker) end
    ticker = nil
    WI:Refresh()
end

-- The test's key, or nil when none runs.
function Debug.Running()
    return test and test.key
end

-- The test's list, or nil when none runs.
function Debug.List()
    return list
end

-- The title line's made-up states, in turn: text and color.
local STATES = {
    { L["Ready"], "GOOD" },
    { L["%d min"]:format(42), "OFF" },
    { L["No Symbol of Divinity"], "BAD" },
    { L["Updates after combat"], "WARN" },
}

-- Shows the title line's next made-up state, then the real one again.
function Debug.NextStatus()
    if not test then return end
    statusAt = (statusAt + 1) % (#STATES + 1)
    ns.Panel.Status()
end

-- The title line's made-up state: text and color, or nil for the real one.
function Debug.Status()
    if not test then return nil end
    local s = STATES[statusAt]
    if s then return s[1], s[2] end
    return L["Test"], "LABEL"
end

-- /wi debug ...
function Debug.Command(rest)
    local key, num = WI:GetArgs(rest, 2)
    key = key and key:lower()
    if key == "off" then
        Debug.Stop()
    elseif key == "status" then
        Debug.NextStatus()
    elseif not key then
        if test then Debug.Stop() else Debug.Start("10") end
    else
        Debug.Start(key, tonumber(num))
    end
end
