-- The list on screen, and the key binding's hidden button.
--
-- Each row is a secure button: in combat, a click casts Divine Intervention on that
-- person, through the game, like an action button ([combat] in its macro: out
-- of combat a stray click before the pull casts nothing). What a row casts on, how many
-- rows there are, where the list sits and whether it shows can only change out
-- of combat (Fill, from WI:Refresh). During a fight only the look changes: a
-- row fades while its person is out of range and shows a skull when they're
-- dead. The game may answer those two with secret values; those go straight to
-- SetAlphaFromBoolean, which takes them, and are never compared.

local ADDON, ns = ...
local WI = ns
local L = LibStub("AceLocale-3.0"):GetLocale(ADDON)
local Look, Roster = ns.Look, ns.Roster
local Window = LibStub("LibWindow-1.1")

local Panel = {}
ns.Panel = Panel

local WIDTH = 230   -- room for a first and last name beside three marks
local PAD = 6
local HEADER = 20   -- the title line
local ROW_H = 20
local GAP = 2       -- between rows
local ICON = 14
local MAX_ROWS = 10
local FAR = 0.4     -- a row's alpha while its person is out of range, times its own
local COVERED = 0.65   -- the alpha of someone who comes back on their own
local TICK = 0.2    -- seconds between range and death checks
local STATUS_TICK = 10   -- seconds between cooldown text updates
local CROP = { 0.08, 0.92, 0.08, 0.92 }   -- an icon's built-in border, cut off

local f            -- the placed frame, tall enough for the most names
local box          -- the visible list inside it
local rows = {}    -- its rows, made as needed, reused
local rowOf = {}   -- unit -> the row showing them
local top          -- the key binding's button

-- Rows ------------------------------------------------------------------------

-- A row's tooltip: who they are, what they can do, what a click does.
local function rowTooltip(row)
    local e = row.entry
    if not e then return end
    local tip = GameTooltip
    tip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip_SetTitle(tip, e.name, Look.ClassColor(e.class))
    local function line(text, ink) GameTooltip_AddColoredLine(tip, text, Look.Ink(ink), true) end
    if e.rez and e.class == "DRUID" then
        line(L["Rebirth: brings back one person, even in combat."], "TEXT")
    elseif e.rez then
        line(L["Resurrects with %s."]:format(C_Spell.GetSpellName(e.rez.spell)), "TEXT")
    end
    if e.soulstone then line(L["Has a Soulstone: comes back on their own."], "TEXT") end
    if e.reincarnation then
        line(L["Reincarnation: may come back on their own, if it's ready and they carry an Ankh."], "TEXT")
    end
    if e.sim then
        line(L["Test name. A click does nothing."], "OFF")
    elseif not e.unit then
        line(L["A sample name."], "OFF")
    else
        if InCombatLockdown() then
            line(L["Click: Divine Intervention."], "GOOD")
        else
            line(L["In combat, a click casts Divine Intervention. Out of combat it does nothing."], "OFF")
        end
        if e.soulstone then
            line(L["Divine Intervention may be better spent on someone without a Soulstone."], "OFF")
        end
    end
    tip:Show()
end

-- The dead mark: the game's skull, or Daylight UI's white icon in its "bad" color.
local function paintDead(row)
    row.dead:SetTexture(Look.Icon("dead"))
    if Look.Daylight() then
        row.dead:SetVertexColor(Look.Ink("BAD"):GetRGB())
    else
        row.dead:SetVertexColor(1, 1, 1)
    end
end

local function makeRow(i)
    local row = CreateFrame("Button", "WipeInsuranceRow" .. i, box, "SecureActionButtonTemplate")
    -- The click casts on the press or the release, as the player's
    -- "cast on key down" setting says: the button hears both.
    row:RegisterForClicks("AnyUp", "AnyDown")
    row:SetHeight(ROW_H)

    row.stripe = row:CreateTexture(nil, "ARTWORK")
    row.stripe:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(2)

    row.dead = row:CreateTexture(nil, "OVERLAY")
    paintDead(row)
    row.dead:SetSize(ICON, ICON)
    row.dead:SetPoint("RIGHT", -2, 0)
    row.dead:SetAlpha(0)

    -- Up to three marks, right to left, left of the skull's place.
    row.icons = {}
    for n = 1, 3 do
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON, ICON)
        icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
        if n == 1 then
            icon:SetPoint("RIGHT", row.dead, "LEFT", -3, 0)
        else
            icon:SetPoint("RIGHT", row.icons[n - 1], "LEFT", -2, 0)
        end
        row.icons[n] = icon
    end

    row.name = Look.Text(row, "body")
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.name:SetPoint("LEFT", row.stripe, "RIGHT", 6, 0)

    row.hover = Look.Hover(row)
    row:SetScript("OnEnter", rowTooltip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

-- Paints a row from its entry: class color, name, marks. Safe in combat.
local function paintRow(row)
    local e = row.entry
    if not e then return end
    local class = Look.ClassColor(e.class)
    row.stripe:SetVertexColor(class:GetRGB())
    row.name:SetText(e.name)
    row.name:SetTextColor(class:GetRGB())

    local marks = Roster.Marks(e)
    for n, icon in ipairs(row.icons) do
        local spell = marks[#marks - n + 1]   -- the first mark sits furthest left
        if spell then
            icon:SetTexture(C_Spell.GetSpellTexture(spell))
            icon:Show()
        else
            icon:Hide()
        end
    end
    local leftmost = row.icons[#marks] or row.dead
    row.name:SetPoint("RIGHT", leftmost, "LEFT", -4, 0)
    row.base = e.soulstone and COVERED or 1
    row:SetAlpha(row.base)
end

-- What a row casts, set out of combat. A sample row casts nothing.
-- Only in combat: [combat] is checked by the game at the click, so a stray
-- click before the pull casts nothing.
local function arm(row, unit, spellName)
    if unit then
        row:SetAttribute("type", "macro")
        row:SetAttribute("macrotext", "/cast [@" .. unit .. ",combat] " .. spellName)
    else
        row:SetAttribute("type", nil)
        row:SetAttribute("macrotext", nil)
    end
end

-- One line in chat when a click did nothing because you're not in combat (the
-- button hears both the press and the release, so at most once a few seconds).
local saidAt = 0
local function notInCombat()
    if InCombatLockdown() or IsShiftKeyDown() or GetTime() - saidAt < 5 then return end   -- shift: moving it
    saidAt = GetTime()
    WI:Print(L["Divine Intervention from WipeInsurance only casts in combat."])
end

-- Range and death, a few times a second while the list shows.
local function check(row)
    local sim = row.entry and row.entry.sim
    if sim then   -- a test's made-up states (Debug.lua)
        row:SetAlpha(sim.far and row.base * FAR or row.base)
        row.dead:SetAlpha(sim.dead and 1 or 0)
        return
    end
    local unit = row.entry and row.entry.unit
    if not unit then
        row:SetAlpha(row.base)
        row.dead:SetAlpha(0)
        return
    end
    local near = C_Spell.IsSpellInRange(WI.DI, unit)
    if issecretvalue(near) or near ~= nil then
        row:SetAlphaFromBoolean(near, row.base, row.base * FAR)
    else
        row:SetAlpha(row.base)   -- the game can't tell: shown as reachable
    end
    row.dead:SetAlphaFromBoolean(UnitIsDeadOrGhost(unit), 1, 0)
end

-- The frame ------------------------------------------------------------------
--
-- Two frames: `f`, which is placed (shift-drag, saved by LibWindow) and is
-- always tall enough for the most names the options allow, and `box`, the
-- visible list inside it, as tall as what it shows. The box sits at f's top
-- edge and grows down, or at its bottom edge and grows up (Options: Grows), so
-- that edge stays put whatever the group. Growing up, the title is at the
-- bottom and the best pick just above it.

-- Whether the list grows up from its bottom edge.
local function growsUp()
    return WI.db.profile.grow == "up"
end

-- The edge the list grows from ("TOP" or "BOTTOM"), and which way is away
-- from it (-1 down, 1 up).
local function growEdge()
    if growsUp() then return "BOTTOM", 1 end
    return "TOP", -1
end

-- A tooltip of lines over owner: each a text and its color ("VALUE", "WARN"...).
local function showTip(owner, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    for i = 1, select("#", ...), 2 do
        local text, ink = select(i, ...)
        GameTooltip_AddColoredLine(GameTooltip, text, Look.Ink(ink), true)
    end
    GameTooltip:Show()
end

-- Where the list sits and its size, from the profile (window: LibWindow's
-- position, in screen units, held by the nearest screen edge or corner). Out
-- of combat only: the list holds secure buttons.
function Panel.Place()
    if InCombatLockdown() then return end
    Window.RegisterConfig(f, WI.db.profile.window)
    Window.SetScale(f, WI.db.profile.scale)   -- also puts it back where it was
end

-- Shift-drag moves the list, from its title line or any name, unless it's
-- locked. Never in combat.
local dragging = false

local function startDrag()
    if not IsShiftKeyDown() or WI.db.profile.locked or InCombatLockdown() then return end
    dragging = true
    Window.OnDragStart(f)
end

local function stopDrag()
    if not dragging then return end
    dragging = false
    Window.OnDragStop(f)   -- saves where it was dropped
end

-- Lets a part of the list start a shift-drag.
local function dragFrom(part)
    part:RegisterForDrag("LeftButton")
    part:SetScript("OnDragStart", startDrag)
    part:SetScript("OnDragStop", stopDrag)
end

-- Whether the list should show now. A test or the sample always shows.
local function wanted(madeUp)
    if madeUp then return true end
    if not WI:KnowsDI() then return false end
    local show = WI.db.profile.show
    if show == "never" or not IsInGroup() then return false end
    return show ~= "instance" or WI:InDungeonOrRaid()
end

-- The height of a list showing n rows (the note's line when n is 0).
local function heightFor(n)
    local body = n > 0 and (n * ROW_H + (n - 1) * GAP) or ROW_H
    return PAD * 2 + HEADER + body
end

-- Puts the box at f's growing edge, the title line at the box's, and the note
-- next to the title line. Out of combat only.
local function layHeader()
    local edge, y = growEdge()
    box:ClearAllPoints()
    box:SetPoint(edge .. "LEFT", f, edge .. "LEFT")
    box:SetPoint(edge .. "RIGHT", f, edge .. "RIGHT")

    box.gear:ClearAllPoints()
    box.gear:SetPoint(edge .. "RIGHT", box, edge .. "RIGHT", -PAD - 2, y * (PAD + 3))
    box.title:ClearAllPoints()
    box.title:SetPoint(edge .. "LEFT", box, edge .. "LEFT", PAD + 2, y * (PAD + 3))
    box.handle:ClearAllPoints()
    box.handle:SetPoint(edge .. "LEFT", box, edge .. "LEFT", 0, 0)
    box.handle:SetPoint(edge .. "RIGHT", box, edge .. "RIGHT", -PAD - 18, 0)   -- up to the gear
    box.handle:SetHeight(PAD + HEADER)
    box.note:ClearAllPoints()
    box.note:SetPoint(edge .. "LEFT", box, edge .. "LEFT", PAD + 2, y * (PAD + HEADER + 3))
    box.note:SetPoint(edge .. "RIGHT", box, edge .. "RIGHT", -PAD - 2, y * (PAD + HEADER + 3))
end

-- Puts row i in its place, counted from the title line.
local function layRow(row, i)
    local edge, away = growEdge()
    local y = away * (PAD + HEADER + (i - 1) * (ROW_H + GAP))
    row:ClearAllPoints()
    row:SetPoint(edge .. "LEFT", box, edge .. "LEFT", PAD, y)
    row:SetPoint(edge .. "RIGHT", box, edge .. "RIGHT", -PAD, y)
end

function Panel.Build()
    f = CreateFrame("Frame", "WipeInsurancePanel", UIParent)
    Panel.frame = f
    f:SetSize(WIDTH, heightFor(1))
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:Hide()

    box = CreateFrame("Frame", nil, f, "BackdropTemplate")

    box.gear = CreateFrame("Button", nil, box)
    box.gear:SetSize(14, 14)
    box.gear.icon = box.gear:CreateTexture(nil, "ARTWORK")
    box.gear.icon:SetAllPoints()
    box.gear.icon:SetDesaturated(true)   -- the plain look's gear is gold art; Daylight UI's is white
    box.gear:SetScript("OnClick", function() WI:OpenOptions() end)
    box.gear:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(Look.Accent():GetRGB())
        showTip(self, L["Options (/wi)"], "VALUE", L["Shift-drag the list to move it."], "OFF")
    end)
    box.gear:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(Look.Ink("LABEL"):GetRGB())
        GameTooltip:Hide()
    end)

    box.title = Look.Text(box, "small")
    box.title:SetText(L["WipeInsurance"])

    box.status = Look.Text(box, "small")
    box.status:SetPoint("RIGHT", box.gear, "LEFT", -6, 0)
    box.status:SetJustifyH("RIGHT")

    box.note = Look.Text(box, "small")
    box.note:SetJustifyH("LEFT")
    box.note:SetText(L["Nobody in your group can bring everyone back."])

    -- The title line: shift-drag moves the list (the names do too).
    box.handle = CreateFrame("Frame", nil, box)
    box.handle:EnableMouse(true)
    dragFrom(box.handle)

    -- The key binding, right after the title: "[s-F]", or "[No keybind]". A
    -- click opens the game's Key Bindings. Cut short with "..." when the title
    -- line has no room for all of it; the tooltip gives it whole. Hidden while
    -- you carry no Symbol of Divinity (Panel.Status).
    box.key = CreateFrame("Button", nil, box)
    box.key:SetFrameLevel(box.handle:GetFrameLevel() + 2)   -- over the drag area
    box.key:SetHeight(14)
    box.key:SetPoint("LEFT", box.title, "RIGHT", 6, 0)
    box.key:SetPoint("RIGHT", box.status, "LEFT", -6, 0)
    box.key.text = Look.Text(box.key, "small")
    box.key.text:SetPoint("LEFT")
    box.key.text:SetPoint("RIGHT")
    box.key.text:SetJustifyH("LEFT")
    box.key.text:SetWordWrap(false)
    box.key:SetScript("OnClick", function() WI:OpenBindings() end)
    box.key:SetScript("OnEnter", function(self)
        local key = WI:KeyText()
        if key then
            showTip(self, L["Key for Divine Intervention on your first pick: %s"]:format(key), "VALUE",
                L["Click: set it in the game's key bindings."], "TEXT")
        else
            showTip(self, L["No key for Divine Intervention on your first pick."], "WARN",
                L["Click: set it in the game's key bindings."], "TEXT")
        end
    end)
    box.key:SetScript("OnLeave", function() GameTooltip:Hide() end)

    layHeader()

    local since, statusSince = 0, 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since, statusSince = since + elapsed, statusSince + elapsed
        if statusSince >= STATUS_TICK then
            statusSince = 0
            Panel.Status()
        end
        if since < TICK then return end
        since = 0
        for _, row in ipairs(rows) do
            if row:IsShown() then check(row) end
        end
    end)

    -- The key binding clicks this hidden button: Divine Intervention on the
    -- first of your top three picks who isn't dead.
    top = CreateFrame("Button", WI.TOP_BUTTON, UIParent, "SecureActionButtonTemplate")
    top:RegisterForClicks("AnyUp", "AnyDown")
    top:SetAttribute("type", "macro")
    top:HookScript("OnClick", function(self)
        if not self:GetAttribute("macrotext") then
            WI:Print(L["Nobody in your group can bring everyone back."])
        else
            notInCombat()
        end
    end)

    Panel.Repaint()
end

-- The key binding's cast, only in combat:
-- "/cast [@raid3,nodead,combat][@party1,nodead,combat] Divine Intervention".
local function armTop(list, spellName)
    local picks = {}
    for i = 1, math.min(3, #list) do picks[i] = "[@" .. list[i].unit .. ",nodead,combat]" end
    top:SetAttribute("macrotext", #picks > 0 and ("/cast " .. table.concat(picks) .. " " .. spellName) or nil)
end

-- Fills the list from Roster.list (or a test, or the sample), sizes and shows
-- it. Out of combat only (WI:Refresh).
function Panel.Fill()
    local p = WI.db.profile
    local madeUp = ns.Debug.List() or (WI:Previewing() and Roster.Sample()) or nil
    local list = madeUp or Roster.list
    local spellName = C_Spell.GetSpellName(WI.DI)
    local most = math.min(p.rows, MAX_ROWS)
    local n = math.min(#list, most)

    layHeader()
    wipe(rowOf)
    for i = 1, n do
        local row = rows[i]
        if not row then
            row = makeRow(i)
            row:HookScript("OnClick", function(self)
                if self.entry and self.entry.unit then notInCombat() end
            end)
            dragFrom(row)
            rows[i] = row
        end
        local e = list[i]
        row.entry = e
        arm(row, e.unit, spellName)
        if e.unit then rowOf[e.unit] = row end
        layRow(row, i)
        paintRow(row)
        check(row)
        row:Show()
    end
    for i = n + 1, #rows do
        rows[i].entry = nil
        arm(rows[i], nil)
        rows[i]:Hide()
    end
    armTop(Roster.list, spellName)

    box.note:SetShown(n == 0)
    f:SetSize(WIDTH, heightFor(most))
    box:SetHeight(heightFor(n))
    Look.Window(box)
    Panel.Place()   -- the size and scale, from the same spot
    f:SetShown(wanted(madeUp))
end

-- Repaints one person's row after their Soulstone came or went. Safe in combat.
function Panel.PaintUnit(unit)
    local row = rowOf[unit]
    if row then
        paintRow(row)
        check(row)
    end
end

-- The title line's right side: what matters most about Divine Intervention now.
-- Without a Symbol of Divinity the key can't cast, so it isn't shown.
-- Nothing is worked out while the list is hidden (WI:Refresh calls this right
-- after showing it), and a text and color already showing aren't set again.
local statusText, statusColor

function Panel.Status()
    if not f or not f:IsShown() then return end
    local symbols = WI:Symbols()
    box.key:SetShown(symbols > 0)
    local text, ink = "", "OFF"
    if ns.Debug.Running() then
        text, ink = ns.Debug.Status()
    elseif WI:Previewing() then
        text, ink = L["Sample"], "LABEL"
    elseif WI:Waiting() then
        text, ink = L["Updates after combat"], "WARN"
    elseif symbols == 0 then
        text, ink = L["No Symbol of Divinity"], "BAD"
    else
        local left = WI:CooldownLeft()
        if left == 0 then
            text, ink = L["Ready"], "GOOD"
        elseif left then
            text = L["%d min"]:format(math.ceil(left / 60))
        end
    end
    -- A change of look makes new color objects (Look.Restyle), so it repaints.
    local color = Look.Ink(ink)
    if text == statusText and color == statusColor then return end
    statusText, statusColor = text, color
    box.status:SetText(text)
    box.status:SetTextColor(color:GetRGB())
end

-- The key after the title, read again (UPDATE_BINDINGS: whenever a key changes).
function Panel.Key()
    if not box then return end
    local key = WI:KeyText()
    if key then
        box.key.text:SetText("[" .. key .. "]")
        box.key.text:SetTextColor(Look.Ink("VALUE"):GetRGB())
    else
        box.key.text:SetText(L["[No keybind]"])
        box.key.text:SetTextColor(Look.Ink("WARN"):GetRGB())
    end
end

-- Every color, icon and the shell again: once built, when Daylight UI's skin
-- dresses the list, and when the player changes its look.
function Panel.Repaint()
    box.title:SetTextColor(Look.Ink("LABEL"):GetRGB())
    box.note:SetTextColor(Look.Ink("OFF"):GetRGB())
    box.gear.icon:SetTexture(Look.Icon("gear"))
    box.gear.icon:SetVertexColor(Look.Ink("LABEL"):GetRGB())
    for _, row in ipairs(rows) do
        Look.PaintHover(row.hover)
        paintDead(row)
        paintRow(row)
    end
    if not InCombatLockdown() then Look.Window(box) end
    Panel.Status()
    Panel.Key()
end
