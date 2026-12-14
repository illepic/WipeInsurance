-- Made-up groups: the sample, and tests of the list without a real raid.
--   /wi test            the sample: a party with one of everything, to see and
--                       place the list (also the options' button, and Daylight
--                       UI's unlock and test modes)
--   /wi debug 10        a made-up 10-person raid (also 5, 20, 40)
--   /wi debug nobody    a group where nobody can bring anyone back
--   /wi debug stones    every healer has a Soulstone
--   /wi debug status    the title line's next state (ready, cooldown, no Symbol, in combat)
--   /wi debug off       back to your real group
-- The made-up people go through the same rules as a real group (Roster.Pick):
-- classes, offline people, Soulstones. While they show, some of them die and
-- wander out of range now and then, so the fading, the dead look and the
-- change of order can be seen.
-- /wi debug lists the order and who was left out in chat.
-- Made-up rows never cast anything.

local ADDON, ns = ...
local WI = ns
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)
local random = math.random

local Debug = {}
ns.Debug = Debug

-- The made-up groups, by their /wi debug word: how many people (you included)
-- and what kind of group.
local TESTS = {
    sample = { kind = "sample" },
    ["5"] = { size = 5 },
    ["10"] = { size = 10 },
    ["20"] = { size = 20 },
    ["40"] = { size = 40 },
    nobody = { size = 10, kind = "nobody" },
    stones = { size = 10, kind = "stones" },
}

-- The sample's people: one of every class that can bring the group back, and
-- someone with a Soulstone. Each: name, class, has a Soulstone.
local SAMPLE = {
    { "Bartholomeus Wintermantle", "PRIEST" },
    { "Anara Morrow", "PALADIN" },
    { "Aurelia Ashford", "SHAMAN" },
    { "Athena Dunmere", "DRUID" },
    { "Morvane Grimsby", "WARLOCK", true },
}

-- How common each class is in a made-up raid (out of 23).
local MIX = {
    WARRIOR = 4, ROGUE = 3, MAGE = 3, PRIEST = 3, HUNTER = 2,
    WARLOCK = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2,
}
local CLASS_ORDER = { "WARRIOR", "ROGUE", "MAGE", "PRIEST", "HUNTER", "WARLOCK", "PALADIN", "SHAMAN", "DRUID" }
local CANT_REZ = { "WARRIOR", "ROGUE", "MAGE", "HUNTER" }

-- The longest names WoW: Forever allows: 12 letters for the first name and 12
-- for the last. A new group's first row always gets one of them (one has an
-- accent, which names may have).
local LONGEST = { "Bartholomeus Wintermantle", "Maximilienne Wolfshammers", "Aurélianthea Stormwhisper" }

-- First and last names, as WoW: Forever characters have.
local NAMES = {
    "Anara Morrow", "Aurelia Ashford", "Athena Dunmere", "Dornic Hale", "Ellowyn Brightwater",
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

local asked      -- the group asked for (/wi test, /wi debug): one of TESTS, or nil
local shown      -- the group showing: `asked`, or the sample while Daylight UI previews the list
local group      -- its made-up members
local ticker     -- moves people now and then
local statusAt   -- the title line's state shown, 0 = the real one

local function pickClass()
    local r = random(23)
    for _, class in ipairs(CLASS_ORDER) do
        r = r - MIX[class]
        if r <= 0 then return class end
    end
end

-- One made-up member, alive, online and in range. sim: their made-up death
-- and range, which the rows show (Panel.lua).
local function member(index, name, class, soulstone)
    return { name = name, class = class, online = true, soulstone = soulstone, index = index,
        sim = { far = false, dead = false } }
end

-- The made-up members of a group: { name, class, online, soulstone, index, sim }.
local function makeGroup(t)
    local members = {}
    if t.kind == "sample" then
        for i, who in ipairs(SAMPLE) do members[i] = member(i, who[1], who[2], who[3]) end
        return members
    end
    for i = 1, t.size - 1 do   -- you're the last one
        local m = member(i, NAMES[i], t.kind == "nobody" and CANT_REZ[random(#CANT_REZ)] or pickClass())
        m.online = random(CHANCE_OFFLINE) > 1
        m.sim.far = random(CHANCE_FAR) == 1
        members[i] = m
    end
    if t.kind == "stones" then
        for _, m in ipairs(members) do
            if ns.Roster.REZ[m.class] then m.soulstone = true end
        end
    elseif t.kind ~= "nobody" then
        -- Each warlock puts their Soulstone on someone.
        for _, m in ipairs(members) do
            if m.class == "WARLOCK" then members[random(#members)].soulstone = true end
        end
    end
    return members
end

-- Some people die, come back, or move in and out of range.
local function step()
    for _, m in ipairs(group) do
        if random(5) == 1 then m.sim.far = not m.sim.far end
        if random(8) == 1 then m.sim.dead = not m.sim.dead end
    end
end

-- Makes the group for t (one of TESTS), or none for nil, and starts or stops
-- the timer that moves its people.
local function show(t)
    shown, group, statusAt = t, t and makeGroup(t), 0
    if group then
        -- The first row of a new group gets the longest name WoW: Forever allows.
        local first = ns.Roster.Pick(group)[1]
        if first then group[first.index].name = LONGEST[random(#LONGEST)] end
    end
    if group and not ticker then
        ticker = WI:ScheduleRepeatingTimer(step, STEP)
    elseif not group and ticker then
        WI:CancelTimer(ticker)
        ticker = nil
    end
end

-- The made-up list to show, or nil for your real group: the group asked for,
-- or the sample while Daylight UI's unlock or test mode previews the list.
-- Out of combat only (Panel.Fill).
function Debug.List()
    local want = asked or (ns.Daylight.Previewing() and TESTS.sample) or nil
    if want ~= shown then show(want) end
    return group and ns.Roster.Pick(group)
end

-- Whether the list shows made-up names.
function Debug.Running()
    return shown ~= nil
end

-- Shows a made-up group, a new one each time. key: one of TESTS' keys. True
-- when it did. Out of combat only: the list can't change in one.
function Debug.Start(key)
    if not WI:OutOfCombat() then return false end
    if not TESTS[key] then
        WI:Print(L["/wi debug 5, 10, 20, 40, nobody, stones, status or off."])
        return false
    end
    asked, shown = TESTS[key], nil
    WI:Refresh()
    return true
end

-- Back to your real group.
function Debug.Stop()
    if not WI:OutOfCombat() then return end
    asked = nil
    WI:Refresh()
end

-- /wi test and the options' button: shows or hides the sample.
function Debug.ToggleSample()
    if asked == TESTS.sample then Debug.Stop() else Debug.Start("sample") end
end

-- Chat: the list's order, and who was left out and why.
local function report()
    local list = ns.Roster.Pick(group)
    WI:Print(L["Test: %d people. %d listed:"]:format(#group + 1, #list))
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

-- The title line's made-up states, in turn: text and color.
local STATES = {
    { L["Ready"], "GOOD" },
    { L["%d min"]:format(42), "OFF" },
    { L["No Symbol of Divinity"], "BAD" },
    { L["Updates after combat"], "WARN" },
}

-- Shows the title line's next made-up state, then the real one again.
function Debug.NextStatus()
    if not shown then return end
    statusAt = (statusAt + 1) % (#STATES + 1)
    ns.Panel.Status()
end

-- The title line while made-up names show: text and color.
function Debug.Status()
    local s = STATES[statusAt]
    if s then return s[1], s[2] end
    return L["Sample"], "LABEL"
end

-- /wi debug ...
function Debug.Command(rest)
    local key = WI:GetArgs(rest, 1)
    key = key and key:lower()
    if key == "off" or (not key and asked) then
        Debug.Stop()
    elseif key == "status" then
        Debug.NextStatus()
    elseif Debug.Start(key or "10") then
        report()
    end
end
