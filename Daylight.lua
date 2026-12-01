-- Daylight UI, when it's loaded. If it isn't, this file does nothing and the
-- list keeps its own look, dragged by its title.
--
-- With it:
--   * the list gets a handle in /dui unlock (its spot saved in the player's
--     Daylight UI profile) and a sample in /dui test;
--   * Daylight UI's Skins module dresses it (Look.UseDaylight): Daylight UI's
--     window, the player's font, colors, accent and icons. With the Skins module
--     turned off, the list keeps its own look, as the player chose;
--   * the options window (Ace3) is dressed by the Skins module by itself.
-- Only Daylight UI's public API is used (DaylightUI/API.md). The rows are secure
-- buttons: only their colors and icons are restyled, never their size or place.

local ADDON, ns = ...
local WI = ns
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)

local Daylight = {}
ns.Daylight = Daylight

local NEEDS_MINOR = 7   -- test parts, samples while previewing and skins: Daylight UI's API 1.7

-- Daylight UI's API, when it's loaded and new enough.
local function daylightAPI()
    local D = DaylightUI
    local API = D and D.API
    if not API or API.major ~= 1 or API.minor < NEEDS_MINOR then return nil end
    return API
end

-- Called once the list is built (WI:OnEnable).
function Daylight.Setup()
    local API = daylightAPI()
    if not API then return end
    local me = API.For(ADDON)
    Daylight.me = me

    me.RegisterMover(ns.Panel.frame, "panel", L["WipeInsurance"], { "CENTER", UIParent, "CENTER", -320, 60 })
    me.RegisterTestPart("panel", L["WipeInsurance"])
    me.On("UnlockChanged", function() WI:RefreshSoon() end)
    me.On("TestModeChanged", function() WI:RefreshSoon() end)

    me.RegisterSkin(ADDON, function(kit)
        ns.Look.UseDaylight(API, kit)
        ns.Panel.Repaint()
    end)
    -- The player changed the font, accent or another look setting.
    me.On("StyleChanged", function()
        if not ns.Look.Daylight() then return end
        ns.Look.Restyle()
        ns.Panel.Repaint()
    end)
end

-- Whether Daylight UI places the list (its mover) instead of our own dragging.
function Daylight.Places()
    return Daylight.me ~= nil
end

-- Whether Daylight UI wants the list's sample shown: unlock mode, or test mode
-- with WipeInsurance ticked.
function Daylight.Previewing()
    return Daylight.me ~= nil and Daylight.me.IsPreviewing("panel") == true
end
