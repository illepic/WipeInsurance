-- The options page (Esc > Options > AddOns > WipeInsurance), its Profiles page
-- and the /wi commands, all built by AceConfig from the one table below. With
-- Daylight UI's Skins module on, the pages take Daylight UI's look.

-- ADDON: this addon's folder name. ns: the table shared by this addon's files.
local ADDON, ns = ...
-- The addon object, made from ns in WipeInsurance.lua.
local WI = ns
-- All player-facing text (Locales\enUS.lua).
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)

-- The addon's icon (the game's own Divine Intervention icon), shown in the introduction.
local ICON = "Interface\\Icons\\Spell_Nature_TimeStop"
-- Crop the icon's built-in border: left, right, top, bottom, as fractions.
local TRIM = { 0.07, 0.93, 0.07, 0.93 }

local function notPaladin() return not WI.isPaladin end
local function withDaylight() return ns.Daylight.Places() end

-- The whole options table, which AceConfig turns into both the options page
-- and the /wi commands. Each entry's key is also its /wi command name
-- (/wi list rows 7, /wi list grow up, /wi test...).
function WI:GetOptions()
    -- The test groups' dropdown: Off, then Debug.lua's tests in their order.
    local testValues, testOrder = { off = L["Off"] }, { "off" }
    for _, t in ipairs(ns.Debug.TESTS) do
        testValues[t.key] = t.label
        testOrder[#testOrder + 1] = t.key
    end

    return {
        type = "group",
        name = ADDON,
        -- By default, each option reads and writes the profile setting of the
        -- same name (show, rows, grow...), and the list is rebuilt (after
        -- combat, if one is on).
        get = function(info) return self.db.profile[info[#info]] end,
        set = function(info, v)
            self.db.profile[info[#info]] = v
            self:Refresh()
        end,
        args = {
            -- The icon, one line about the addon, and its version.
            intro = {
                type = "description", order = 0, fontSize = "medium",
                image = ICON, imageCoords = TRIM, imageWidth = 40, imageHeight = 40,
                name = function()
                    local version = C_AddOns.GetAddOnMetadata(ADDON, "Version")   -- from the .toc
                    return L["Who in your group can bring everyone back after a wipe. In combat, click a name to cast Divine Intervention on that person: they live through the wipe and resurrect the rest of you."]
                        .. "\n|cff999999" .. L["Version %s"]:format(version) .. "|r"
                end,
            },
            forPaladins = {
                type = "description", order = 1, fontSize = "medium",
                name = L["WipeInsurance is for paladins."],
                hidden = function() return self.isPaladin end,
            },
            -- What the list shows, and how.
            list = {
                type = "group", inline = true, order = 10, name = L["The list"],
                disabled = notPaladin,
                args = {
                    show = { type = "select", order = 1, width = "double", name = L["Show it"],
                        desc = L["The key binding works either way."],
                        values = { group = L["In a party or raid"], instance = L["Only in dungeons and raids"], never = L["Never"] },
                        sorting = { "group", "instance", "never" } },
                    rows = { type = "range", order = 2, min = 1, max = 10, step = 1, name = L["Names"],
                        desc = L["How many names the list shows at most, best first."] },
                    grow = { type = "select", order = 3, name = L["Grows"],
                        desc = L["Up keeps the list's bottom edge in place, for a list near the bottom of your screen: the title sits at the bottom, the best pick just above it."],
                        values = { down = L["Down"], up = L["Up"] },
                        sorting = { "down", "up" } },
                    covered = { type = "toggle", order = 4, width = "full", name = L["List people with a Soulstone"],
                        desc = L["They come back on their own, so they're listed last, dimmed."] },
                    scale = { type = "range", order = 5, min = 0.6, max = 1.6, step = 0.05, isPercent = true, name = L["Size"] },
                },
            },
            -- Where it sits: Daylight UI's mover, or dragging by the title.
            place = {
                type = "group", inline = true, order = 20, name = L["Place"],
                disabled = notPaladin,
                args = {
                    daylight = { type = "description", order = 1, name = L["Move it with Daylight UI: /dui unlock."],
                        hidden = function() return not withDaylight() end, cmdHidden = true },
                    locked = { type = "toggle", order = 2, name = L["Lock it"],
                        desc = L["When unlocked, drag the list by its title."],
                        hidden = withDaylight,
                        set = function(_, v) self.db.profile.locked = v end },
                    reset = { type = "execute", order = 3, name = L["Back to the middle"],
                        hidden = withDaylight,
                        func = function()
                            self.db.profile.spot = nil
                            ns.Panel.Place()
                        end },
                },
            },
            test = { type = "execute", order = 30, name = L["Show a sample"],
                desc = L["Made-up names, to see and place the list when you're not in a group. /wi test does the same."],
                disabled = notPaladin,
                func = function() self:ToggleSample() end },
            bind = { type = "execute", order = 31, name = L["Set a key"],
                desc = L["In combat, a key that casts Divine Intervention on your first pick who isn't dead (then the second, then the third). It's under WipeInsurance in the game's key bindings."],
                disabled = notPaladin,
                func = function() self:OpenBindings() end },
            -- Made-up groups (Debug.lua). Not saved: a test ends with /reload.
            -- /wi debug has its own commands, so this isn't one of /wi's.
            testing = {
                type = "group", inline = true, order = 40, name = L["Testing"],
                disabled = notPaladin, cmdHidden = true,
                args = {
                    about = { type = "description", order = 1,
                        name = L["A made-up group runs through the same rules as a real one. Now and then someone dies or moves out of range. Chat lists the order and who was left out. Test names never cast. Also /wi debug."] },
                    test = { type = "select", order = 2, name = L["Test group"],
                        values = testValues, sorting = testOrder,
                        get = function() return ns.Debug.Running() or "off" end,
                        set = function(_, key)
                            if key == "off" then ns.Debug.Stop() else ns.Debug.Start(key) end
                        end },
                    again = { type = "execute", order = 3, name = L["New group"],
                        disabled = function() return not ns.Debug.Running() end,
                        func = function() ns.Debug.Again() end },
                    status = { type = "execute", order = 4, name = L["Next title state"],
                        desc = L["Shows the title line's states in turn: ready, on cooldown, no Symbol of Divinity, in combat."],
                        disabled = function() return not ns.Debug.Running() end,
                        func = function() ns.Debug.NextStatus() end },
                },
            },
        },
    }
end

-- Register the options page, its Profiles sub-page and the /wi commands.
-- Called once from OnInitialize.
function WI:SetupOptions()
    local AceConfig, AceConfigDialog = LibStub("AceConfig-3.0"), LibStub("AceConfigDialog-3.0")
    AceConfig:RegisterOptionsTable(ADDON, self:GetOptions())
    -- The page's ID in the game's Settings window, so /wi and the gear can open it.
    local _, categoryID = AceConfigDialog:AddToBlizOptions(ADDON, ADDON)
    self.categoryID = categoryID

    -- The Profiles page, made by AceDBOptions from our saved settings.
    local profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
    -- Ace3 shares this page layout with every addon, so widen the "Current
    -- Profile" line in our own copy only: Forever names ("Garreth Stonecrash")
    -- don't fit its default width and wrap onto two lines.
    profiles.args = CopyTable(profiles.args)
    profiles.args.current.width = "double"
    AceConfig:RegisterOptionsTable(ADDON .. "_Profiles", profiles)
    AceConfigDialog:AddToBlizOptions(ADDON .. "_Profiles", L["Profiles"], ADDON)

    -- Another profile, or one copied or reset: the list follows it.
    self.db.RegisterCallback(self, "OnProfileChanged", "Refresh")
    self.db.RegisterCallback(self, "OnProfileCopied", "Refresh")
    self.db.RegisterCallback(self, "OnProfileReset", "Refresh")

    self:RegisterChatCommand("wi", "ChatCommand")
    self:RegisterChatCommand("wipeinsurance", "ChatCommand")
end

-- The options page.
function WI:OpenOptions()
    Settings.OpenToCategory(self.categoryID)
end

-- /wi opens the options page; /wi <option> [value] changes one setting;
-- /wi help lists them; /wi debug ... runs a made-up group (Debug.lua).
-- input: whatever was typed after the command.
function WI:ChatCommand(input)
    input = strtrim(input)
    if input == "" then
        self:OpenOptions()
        return
    end
    local word, after = self:GetArgs(input, 1)
    if word:lower() == "debug" then
        if self.isPaladin then ns.Debug.Command(input:sub(after)) else self:Print(L["WipeInsurance is for paladins."]) end
        return
    end
    -- AceConfigCmd lists every option when given nothing.
    if input:lower() == "help" then input = "" end
    LibStub("AceConfigCmd-3.0"):HandleCommand("wi", ADDON, input)
end
