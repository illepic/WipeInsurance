-- luacheck settings: run `luacheck .` in this folder.
std = "lua51"
max_line_length = false
self = false   -- methods (WI:Name) may leave self unused
exclude_files = { "Libs/", "dist/" }

-- Saved settings, written by the game. _G: the key binding's labels are set on it.
globals = { "WipeInsuranceDB", "_G" }

-- WoW API the addon reads. Add a name here when the code starts using it.
read_globals = {
    "LibStub", "CreateFrame", "UIParent", "GameTooltip", "Settings", "DaylightUI", "CopyTable", "strtrim", "C_AddOns",
    "issecretvalue", "wipe", "IsShiftKeyDown", "CreateColor", "GameTooltip_SetTitle", "GameTooltip_AddColoredLine",
    "WHITE_FONT_COLOR", "HIGHLIGHT_FONT_COLOR", "NORMAL_FONT_COLOR", "GRAY_FONT_COLOR", "GREEN_FONT_COLOR",
    "WARNING_FONT_COLOR", "RED_FONT_COLOR", "GetBindingKey", "GetBindingText", "InCombatLockdown", "GetTime", "C_Timer",
    "C_Spell", "C_SpellBook", "C_Item", "C_UnitAuras", "C_ClassColor",
    "UnitClass", "UnitGUID", "UnitIsUnit", "UnitIsPlayer", "UnitIsConnected", "UnitIsDeadOrGhost",
    "GetUnitName", "GetServerTime", "print", "IsInRaid", "IsInGroup", "IsInInstance", "GetNumGroupMembers", "GetNumSubgroupMembers",
}
