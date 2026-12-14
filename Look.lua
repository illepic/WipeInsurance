-- How the list looks. On its own: a plain dark look in the game's colors. When Daylight
-- UI's Skins module dresses WipeInsurance (Daylight.lua), Look switches to
-- Daylight UI's public API: its window shell, the player's font, its text and
-- class colors, its accent and icons, so the list matches whatever the player
-- picked there. Panel.lua only ever asks Look, so both looks share one layout.

local _, ns = ...

local Look = {}
ns.Look = Look

-- Daylight UI's API and skin kit, once its Skins module has dressed us.
local API, Kit

-- Every text we made, so the skin can give them the player's font.
local texts = {}

-- Colors are the game's color objects (ColorMixin: GetRGB, WrapTextInColorCode),
-- so they go straight to the game's tooltip helpers and text setters.

-- The plain look's text colors: the game's own, by Daylight UI's names for them.
local INK = {
    VALUE = WHITE_FONT_COLOR,
    TEXT = HIGHLIGHT_FONT_COLOR,
    LABEL = NORMAL_FONT_COLOR,
    OFF = GRAY_FONT_COLOR,
    GOOD = GREEN_FONT_COLOR,
    WARN = WARNING_FONT_COLOR,
    BAD = RED_FONT_COLOR,
}

-- The game's fonts for the plain look, by size.
local FONT = {
    small = "GameFontHighlightSmall",
    body = "GameFontHighlight",
    large = "GameFontHighlightMedium",
}

-- The game's icons for the plain look; Daylight UI's own when it dresses us
-- (API.Media points at the file in Daylight UI's folder: nothing is copied).
local ICONS = {
    gear = { plain = "Interface\\Buttons\\UI-OptionsButton", daylight = "ui-options.png" },
    dead = { plain = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", daylight = "ui-meter-deaths.png" },
}

-- Daylight UI's colors as color objects, made once per look change (its API
-- hands out plain r, g, b, and a new table on every call): text colors by
-- name, the accent, and class colors as they're asked for.
local daylightInk, daylightAccent, daylightClass

-- Daylight.lua calls this once Daylight UI's Skins module dresses WipeInsurance.
function Look.UseDaylight(api, kit)
    API, Kit = api, kit
    Look.Restyle()
end

-- Whether the list wears Daylight UI's look.
function Look.Daylight()
    return API ~= nil
end

-- The player's font and colors again, after they changed them in Daylight UI.
function Look.Restyle()
    if not Kit then return end
    daylightInk = {}
    for key, c in pairs(API.Colors()) do daylightInk[key] = CreateColor(c[1], c[2], c[3]) end
    daylightAccent = CreateColor(API.Accent())
    daylightClass = {}
    for _, fs in ipairs(texts) do Kit.Font(fs) end
end

-- A text color. key: VALUE, TEXT, LABEL, OFF, GOOD, WARN or BAD.
function Look.Ink(key)
    return daylightInk and daylightInk[key] or INK[key]
end

-- A class's color.
function Look.ClassColor(token)
    if not API then return C_ClassColor.GetClassColor(token) end
    daylightClass[token] = daylightClass[token] or CreateColor(API.ClassColor(token))
    return daylightClass[token]
end

-- The accent: Daylight UI's, or the game's gold.
function Look.Accent()
    return daylightAccent or NORMAL_FONT_COLOR
end

-- An icon's file: "gear" or "dead".
function Look.Icon(name)
    local icon = ICONS[name]
    return API and API.Media(icon.daylight) or icon.plain
end

-- The window behind the list. Called again after every resize (Daylight UI's
-- shell is laid out to the frame's size).
function Look.Window(frame)
    if API then
        frame:ClearBackdrop()
        API.Skin(frame, { window = true })
        return
    end
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.06, 0.06, 0.07, 0.88)
    frame:SetBackdropBorderColor(1, 1, 1, 0.1)
end

-- A text. size: "small", "body" or "large".
function Look.Text(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", FONT[size] or FONT.body)
    texts[#texts + 1] = fs
    if Kit then Kit.Font(fs) end
    return fs
end

-- The wash under the mouse on a row.
function Look.Hover(row)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetTexture("Interface\\Buttons\\WHITE8X8")
    Look.PaintHover(hover)
    return hover
end

function Look.PaintHover(hover)
    local r, g, b = Look.Accent():GetRGB()
    hover:SetVertexColor(r, g, b, 0.14)
end
