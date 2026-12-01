-- English text for WipeInsurance: the list, its tooltips, the options and chat
-- lines. Other languages go in their own file next to this one.
-- L: the English text. `true` makes English the default, used for any text
-- another language doesn't have. Each line below sets a text to itself.
local L = LibStub("AceLocale-3.0"):NewLocale("WipeInsurance", "enUS", true)
-- AceLocale returns nil when this language isn't needed; then skip the file.
if not L then return end

L["WipeInsurance"] = true

-- The list
L["Nobody in your group can bring everyone back."] = true
L["Options (/wi)"] = true
L["Sample"] = true
L["Updates after combat"] = true
L["No Symbol of Divinity"] = true
L["Ready"] = true
L["%d min"] = true   -- Divine Intervention's cooldown left, in minutes

-- A name's tooltip
L["Resurrects with %s."] = true   -- the resurrect spell's name
L["Rebirth: brings back one person, even in combat."] = true
L["Has a Soulstone: comes back on their own."] = true
L["Reincarnation: may come back on their own, if it's ready and they carry an Ankh."] = true
L["A sample name."] = true
L["Click: Divine Intervention."] = true
L["Divine Intervention may be better spent on someone without a Soulstone."] = true

-- Key binding
L["Divine Intervention on your first pick"] = true

-- Chat
L["You have no Symbol of Divinity: Divine Intervention can't be cast."] = true
L["Not during combat."] = true

-- Options
L["Who in your group can bring everyone back after a wipe. In combat, click a name to cast Divine Intervention on that person: they live through the wipe and resurrect the rest of you."] = true
L["Version %s"] = true
L["Profiles"] = true
L["WipeInsurance is for paladins."] = true
L["The list"] = true
L["Show it"] = true
L["The key binding works either way."] = true
L["In a party or raid"] = true
L["Only in dungeons and raids"] = true
L["Never"] = true
L["Names"] = true
L["How many names the list shows at most, best first."] = true
L["Grows"] = true
L["Up keeps the list's bottom edge in place, for a list near the bottom of your screen: the title sits at the bottom, the best pick just above it."] = true
L["Down"] = true
L["Up"] = true
L["List people with a Soulstone"] = true
L["They come back on their own, so they're listed last, dimmed."] = true
L["Size"] = true
L["Place"] = true
L["Move it with Daylight UI: /dui unlock."] = true
L["Lock it"] = true
L["When unlocked, drag the list by its title."] = true
L["Back to the middle"] = true
L["Show a sample"] = true
L["Made-up names, to see and place the list when you're not in a group. /wi test does the same."] = true
L["Set a key"] = true
L["In combat, a key that casts Divine Intervention on your first pick who isn't dead (then the second, then the third). It's under WipeInsurance in the game's key bindings."] = true

-- Testing (Debug.lua)
L["Testing"] = true
L["A made-up group runs through the same rules as a real one. Now and then someone dies or moves out of range. Chat lists the order and who was left out. Test names never cast. Also /wi debug."] = true
L["Test group"] = true
L["Off"] = true
L["Party of 5"] = true
L["Raid of 10"] = true
L["Raid of 20"] = true
L["Raid of 40"] = true
L["Nobody can resurrect"] = true
L["Every healer has a Soulstone"] = true
L["New group"] = true
L["Next title state"] = true
L["Shows the title line's states in turn: ready, on cooldown, no Symbol of Divinity, in combat."] = true
L["Test"] = true
L["Test: %d people (number %d). %d listed:"] = true
L["Left out: %d offline, %d who can't resurrect."] = true
L["Test name. A click does nothing."] = true
L["/wi debug 5, 10, 20, 40, nobody, stones, status or off."] = true

-- Only in combat
L["Divine Intervention from WipeInsurance only casts in combat."] = true
L["In combat, a click casts Divine Intervention. Out of combat it does nothing."] = true

-- The key after the title
L["[No keybind]"] = true
L["Key for Divine Intervention on your first pick: %s"] = true   -- the key, like "s-F"
L["No key for Divine Intervention on your first pick."] = true
L["Click: set it in the game's key bindings."] = true

-- Mouse keys in the title line, short as on action bars
L["M%d"] = true    -- mouse button N: M4, M5
L["WU"] = true    -- mouse wheel up
L["WD"] = true    -- mouse wheel down
