-- WipeInsurance, for paladins: a short list of who in your group can bring
-- everyone back after a wipe (they can resurrect, or carry a Soulstone), and in combat a
-- click on a name casts Divine Intervention on that person.
--
-- The game's rules shape all of it:
--   * Only a click or a key press can cast. Each row is a secure button the
--     game casts from; the addon never casts or targets by itself.
--   * Secure buttons can't change during combat. The list is built and sorted
--     out of combat (on every group change, when someone steps in or out of
--     range, one last time as combat starts, and again when it ends). In a
--     fight it stays as it was; only its look changes (dead, out of range).
--   * Under the client's addon restrictions (boss fights, some maps) buffs and
--     other values can be secret. Those are never compared; the last answer we
--     could read is kept.
-- Roster.lua decides who is listed and in what order, Panel.lua draws the list,
-- Look.lua is its look, Daylight.lua joins Daylight UI when it's loaded (its
-- test mode and skin), Debug.lua makes the sample and the test groups,
-- Options.lua is the options page and /wi.
--
-- Copyright (C) 2026 Garreth Stonecrash
-- Licensed under the GNU General Public License v3.0 or later. See LICENSE.

-- ADDON: this addon's folder name ("WipeInsurance").
-- ns: a table the game gives every file of this addon, shared between them.
local ADDON, ns = ...

-- The addon object. AceAddon turns ns into it, so every file reaches it as ns.
-- AceConsole adds Print, RegisterChatCommand and GetArgs; AceEvent and AceBucket
-- the events (below); AceTimer the made-up groups' timer (Debug.lua).
local WI = LibStub("AceAddon-3.0"):NewAddon(ns, ADDON, "AceConsole-3.0", "AceEvent-3.0", "AceBucket-3.0", "AceTimer-3.0")
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)

WI.DI = 19752       -- Divine Intervention
WI.SYMBOL = 17033   -- Symbol of Divinity, its reagent

-- The name of the key binding's button, also used in Bindings.xml.
WI.TOP_BUTTON = "WipeInsuranceTopPick"

-- Settings, per profile.
--   show: when the list shows: "group" (in a party or raid), "instance" (in a
--         party or raid inside a dungeon or raid), "never" (the key still works)
--   rows: how many names at most
--   grow: "down" from the list's top edge, or "up" from its bottom edge
--   covered: also list people who come back on their own (a Soulstone)
--   scale: the list's size
--   locked: whether shift-drag is off
--   window: where the list sits, kept by LibWindow (point, x, y and scale)
local defaults = {
    profile = {
        show = "group",
        rows = 5,
        grow = "down",
        covered = true,
        scale = 1,
        locked = false,
        window = { point = "CENTER", x = -320, y = 60 },
    },
}

-- The key binding's labels in the game's Key Bindings page.
_G.BINDING_HEADER_WIPEINSURANCE = L["WipeInsurance"]
_G["BINDING_NAME_CLICK " .. WI.TOP_BUTTON .. ":LeftButton"] = L["Divine Intervention on your first pick"]

-- Events ---------------------------------------------------------------------
--
-- AceEvent calls the method named after each event. AceBucket gathers events
-- that come in bursts (a raid forming, a zone change) into one call a moment
-- later: one rebuild, however many of them came.

local REFRESH = "WIPEINSURANCE_REFRESH"   -- our own message: "rebuild soon"
local RESORT = "WIPEINSURANCE_RESORT"     -- our own message: "someone's range changed"

-- A rebuild asked for during combat waits for it to end.
local waiting = false

function WI:OnInitialize()
    -- Saved settings in WipeInsuranceDB, with profiles. `true` makes every
    -- character start on the shared "Default" profile.
    self.db = LibStub("AceDB-3.0"):New("WipeInsuranceDB", defaults, true)
    -- Another profile, or one copied or reset: the list follows it.
    self.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
    self.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
    self.db.RegisterCallback(self, "OnProfileReset", "Refresh")
    self:SetupOptions()
end

function WI:OnEnable()
    local _, class = UnitClass("player")
    self.isPaladin = class == "PALADIN"
    if not self.isPaladin then return end   -- the options page says it's for paladins

    ns.Panel.Build()
    ns.Daylight.Setup()
    ns.Panel.Place()

    -- Who's in the group, and what they can do: rebuild the list.
    self:RegisterBucketEvent({ "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA", "SPELLS_CHANGED", "UNIT_CONNECTION" },
        0.2, "Refresh")
    self:RegisterBucketMessage(REFRESH, 0.2, "Refresh")
    -- Someone stepped in or out of range (asked at most once a second, Panel.lua).
    self:RegisterBucketMessage(RESORT, 0.2, "Resort")
    -- Divine Intervention's cooldown (asked after every cast) and its reagent: the title line.
    self:RegisterBucketEvent({ "SPELL_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED" }, 0.5, ns.Panel.Status)
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("PLAYER_REGEN_DISABLED")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("UNIT_AURA")
    self:RegisterEvent("UPDATE_BINDINGS", ns.Panel.Key)
end

-- Rebuilds the list now, or as soon as combat ends.
function WI:Refresh()
    if not self.isPaladin then return end
    if InCombatLockdown() then
        waiting = true
        ns.Panel.Status()
        return
    end
    waiting = false
    ns.Roster.Build()
    ns.Panel.Fill()
    ns.Panel.Status()
end

-- One rebuild a moment later, however many asked for it.
function WI:RefreshSoon()
    self:SendMessage(REFRESH)
end

-- Sorts the list again because someone's range changed. Unlike Refresh, in
-- combat it does nothing at all: the fading already shows who's out of range,
-- and the list is sorted again after the fight.
function WI:Resort()
    if not InCombatLockdown() then self:Refresh() end
end

-- One new sort a moment later (Panel.lua asks, out of combat).
function WI:SortSoon()
    self:SendMessage(RESORT)
end

-- Whether a rebuild is waiting for combat to end (the header says so).
function WI:Waiting()
    return waiting
end

function WI:PLAYER_ENTERING_WORLD()
    self:RefreshSoon()
    self:WarnSymbol()
end

-- Combat starts. The game still lets the list change inside this event, so
-- it's sorted one last time by who's in range right now.
function WI:PLAYER_REGEN_DISABLED()
    self:Resort()
    ns.Panel.Status()
    ns.Panel.Pace(true)
end

function WI:PLAYER_REGEN_ENABLED()
    ns.Panel.Pace(false)
    if waiting then self:Refresh() else ns.Panel.Status() end
end

-- A group member's buffs changed: a Soulstone may have come or gone. Most of
-- these only update timers (no buff added or removed); those are skipped.
-- Under the addon restrictions the report itself is secret, and so are the
-- buffs it's about: nothing can be read, so the last Soulstone seen stands.
function WI:UNIT_AURA(_, unit, info)
    if not ns.Roster.InGroup(unit) then return end
    if info then
        local full, added, removed = info.isFullUpdate, info.addedAuras, info.removedAuraInstanceIDs
        if issecretvalue(full) or issecretvalue(added) or issecretvalue(removed) then return end
        if not full and not added and not removed then return end
    end
    if ns.Roster.UpdateSoulstone(unit) then
        ns.Panel.PaintUnit(unit)
        self:RefreshSoon()   -- the order may change (waits for combat to end)
    end
end

-- Divine Intervention -------------------------------------------------------

-- Whether you know Divine Intervention.
function WI:KnowsDI()
    return C_SpellBook.IsSpellKnown(self.DI)
end

-- How many Symbols of Divinity are in your bags.
function WI:Symbols()
    return C_Item.GetItemCount(self.SYMBOL)
end

-- Seconds left on Divine Intervention's cooldown: 0 when ready, nil when you
-- don't know it yet or the game won't say (a secret value).
function WI:CooldownLeft()
    if not self:KnowsDI() then return nil end
    local cd = C_Spell.GetSpellCooldown(self.DI)
    if issecretvalue(cd) or issecretvalue(cd.startTime) or issecretvalue(cd.duration) then return nil end
    -- The global cooldown (1.5 seconds) isn't Divine Intervention's own.
    if cd.duration <= 1.5 then return 0 end
    return math.max(0, cd.startTime + cd.duration - GetTime())
end

-- Whether you're inside a dungeon or raid.
function WI:InDungeonOrRaid()
    local inside, kind = IsInInstance()
    return inside and (kind == "party" or kind == "raid")
end

-- On entering a dungeon or raid without a Symbol of Divinity, one line in chat.
function WI:WarnSymbol()
    if self:KnowsDI() and self:InDungeonOrRaid() and self:Symbols() == 0 then
        self:Print(L["You have no Symbol of Divinity: Divine Intervention can't be cast."])
    end
end

-- True out of combat; in combat, says in chat that it has to wait.
function WI:OutOfCombat()
    if not InCombatLockdown() then return true end
    self:Print(L["Not during combat."])
    return false
end

-- The key binding -------------------------------------------------------------

-- Short names for mouse keys, as action bars show them. The game's shortened
-- key text ("s-F") still writes these out in full ("s-Mouse Button 4"), too
-- long for the title line. No library does only this (LibKeyBound's comes with
-- its whole key-binding mode), so it's ours.
local WHEEL = { MOUSEWHEELUP = L["WU"], MOUSEWHEELDOWN = L["WD"] }

local function shortMouse(base)
    local button = base:match("^BUTTON(%d+)$")
    return button and L["M%d"]:format(tonumber(button)) or WHEEL[base]
end

-- The key for "Divine Intervention on your first pick" as the game shortens it,
-- in the player's language ("s-F", "c-M4"), or nil when there's none.
function WI:KeyText()
    local key = GetBindingKey("CLICK " .. self.TOP_BUTTON .. ":LeftButton")
    if not key then return nil end
    local text = GetBindingText(key, 1)
    local base = key:match("[^%-]+$")   -- the key without its modifiers
    local short = shortMouse(base)
    local long = GetBindingText(base, 1)
    -- The game's text ends with the key's own name: a mouse key's gets the short one.
    if not short or text:sub(-#long) ~= long then return text end
    return text:sub(1, -#long - 1) .. short
end

-- The game's Key Bindings, at WipeInsurance's section.
function WI:OpenBindings()
    if not self:OutOfCombat() then return end
    Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID, _G.BINDING_HEADER_WIPEINSURANCE)
end
