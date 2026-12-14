-- The list on screen, and the key binding's hidden button.
--
-- Each row is a secure button: in combat, a click casts Divine Intervention on that
-- person, through the game, like an action button ([combat] in its macro: out
-- of combat a stray click before the pull casts nothing). What a row casts on, how many
-- rows there are, where the list sits and whether it shows can only change out
-- of combat (Fill, from WI:Refresh). During a fight only the look changes: a
-- row fades while its person is out of range, and shows a skull and a small
-- grey name when they're dead. The game may answer those two with secret
-- values; those go straight to SetAlphaFromBoolean, which takes them, and are
-- never compared.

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
local TOP_H = 30     -- the first row, your best pick: taller, to be easier to click
local GAP = 2       -- between rows
local ICON = 14
local TOP_ICON = 18  -- the first row's marks and skull
local MAX_ROWS = 10
local FAR = 0.4     -- a row's alpha while its person is out of range, times its own
local COVERED = 0.65   -- the alpha of someone who comes back on their own
local TICK = 0.2    -- seconds between range and death checks in combat
local IDLE_TICK = 1 -- and out of combat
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
    if e.rez then
        line(L["Resurrects with %s."]:format(C_Spell.GetSpellName(e.rez.spell)), "TEXT")
    end
    if e.soulstone then line(L["Has a Soulstone: comes back on their own."], "TEXT") end
    if e.reincarnation then
        line(L["Reincarnation: may come back on their own, if it's ready and they carry an Ankh."], "TEXT")
    end
    if e.sim then
        line(L["A sample name. A click does nothing."], "OFF")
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
    -- The first row is your best pick, the one you'll click most: it's taller,
    -- with a larger name and marks.
    local first = i == 1
    local icon = first and TOP_ICON or ICON
    -- The click casts on the press or the release, as the player's
    -- "cast on key down" setting says: the button hears both.
    row:RegisterForClicks("AnyUp", "AnyDown")
    row:SetHeight(first and TOP_H or ROW_H)

    -- Two looks, one over the other, and only one shows (showDead): `live` for
    -- someone alive (class stripe, name, marks), `gone` for someone dead (a
    -- small grey name). A row can't change size in combat, so a dead person's
    -- row keeps its height.
    row.live = CreateFrame("Frame", nil, row)
    row.live:SetAllPoints()
    row.gone = CreateFrame("Frame", nil, row)
    row.gone:SetAllPoints()
    row.gone:SetAlpha(0)

    row.stripe = row.live:CreateTexture(nil, "ARTWORK")
    row.stripe:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.stripe:SetPoint("TOPLEFT")
    row.stripe:SetPoint("BOTTOMLEFT")
    row.stripe:SetWidth(2)

    row.dead = row:CreateTexture(nil, "OVERLAY")
    paintDead(row)
    row.dead:SetSize(icon, icon)
    row.dead:SetPoint("RIGHT", -2, 0)
    row.dead:SetAlpha(0)

    -- Up to three marks, right to left, left of the skull's place.
    row.icons = {}
    for n = 1, 3 do
        local mark = row.live:CreateTexture(nil, "ARTWORK")
        mark:SetSize(icon, icon)
        mark:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
        if n == 1 then
            mark:SetPoint("RIGHT", row.dead, "LEFT", -3, 0)
        else
            mark:SetPoint("RIGHT", row.icons[n - 1], "LEFT", -2, 0)
        end
        row.icons[n] = mark
    end

    row.name = Look.Text(row.live, first and "large" or "body")
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.name:SetPoint("LEFT", row.stripe, "RIGHT", 6, 0)

    row.goneName = Look.Text(row.gone, "small")
    row.goneName:SetJustifyH("LEFT")
    row.goneName:SetWordWrap(false)
    row.goneName:SetPoint("LEFT", 8, 0)
    row.goneName:SetPoint("RIGHT", row.dead, "LEFT", -4, 0)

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
    row.goneName:SetText(e.name)
    row.goneName:SetTextColor(Look.Ink("OFF"):GetRGB())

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

-- What a row casts, set out of combat. A made-up row (Debug.lua) casts nothing.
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

-- Shows a row as dead (the skull and a small grey name) or alive (its usual
-- look). dead: true, false, or the game's secret answer.
local function showDead(row, dead)
    row.dead:SetAlphaFromBoolean(dead, 1, 0)
    row.gone:SetAlphaFromBoolean(dead, 1, 0)
    row.live:SetAlphaFromBoolean(dead, 0, 1)
end

-- A row's range and death, as it looks: one range check and one death check
-- for its person. idle: out of combat, where the order can still change; then
-- it also says whether this person stepped in or out of range since the list
-- was sorted. In combat nothing is compared.
local function check(row, idle)
    local sim, unit = row.entry.sim, row.entry.unit
    if sim then   -- a made-up person's states (Debug.lua)
        row:SetAlpha(sim.far and row.base * FAR or row.base)
        showDead(row, sim.dead)
        return idle and sim.far ~= row.entry.far
    end
    local near = C_Spell.IsSpellInRange(WI.DI, unit)
    if issecretvalue(near) or near ~= nil then
        row:SetAlphaFromBoolean(near, row.base, row.base * FAR)
    else
        row:SetAlpha(row.base)   -- the game can't tell: shown as reachable
    end
    showDead(row, UnitIsDeadOrGhost(unit))
    return idle and Roster.IsFar(near) ~= row.entry.far
end

-- The list last filled in (your group's, or made-up names) and how many of
-- its people have a row.
local listed, filled = {}, 0

-- Seconds between two rounds of checks: a few a second in a fight, one a
-- second out of one (WI tells us when a fight starts and ends).
local pace = IDLE_TICK

function Panel.Pace(fighting)
    pace = fighting and TICK or IDLE_TICK
end

-- The checks on a timer, while the list shows: every row's range and death.
-- Only people on the list are ever asked about, never the rest of the group.
-- In combat that's all, a few times a second, and only for the rows on screen.
-- Out of combat it runs once a second and also asks for a new sort when
-- someone stepped in or out of range (WI:SortSoon): someone with a row, or
-- someone further down the list who could move up.
local function tick()
    local idle = not InCombatLockdown()
    local moved = false
    for i = 1, filled do
        if check(rows[i], idle) then moved = true end
    end
    if idle and (moved or Roster.Moved(listed, filled + 1)) then WI:SortSoon() end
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

-- Whether the list should show now. Made-up names always show.
local function wanted(madeUp)
    if madeUp then return true end
    if not WI:KnowsDI() then return false end
    local show = WI.db.profile.show
    if show == "never" or not IsInGroup() then return false end
    return show ~= "instance" or WI:InDungeonOrRaid()
end

-- The height of a list showing n rows (the note's line when n is 0). The
-- first row is taller than the others.
local function heightFor(n)
    local body = n > 0 and (TOP_H + (n - 1) * (ROW_H + GAP)) or ROW_H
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

-- Puts row i in its place, counted from the title line. Every row after the
-- first sits past the first one's extra height.
local function layRow(row, i)
    local edge, away = growEdge()
    local past = i > 1 and TOP_H - ROW_H or 0
    local y = away * (PAD + HEADER + past + (i - 1) * (ROW_H + GAP))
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

    Panel.Pace(InCombatLockdown())
    local since, statusSince = 0, 0
    f:SetScript("OnUpdate", function(_, elapsed)
        since, statusSince = since + elapsed, statusSince + elapsed
        if statusSince >= STATUS_TICK then
            statusSince = 0
            Panel.Status()
        end
        if since < pace then return end
        since = 0
        tick()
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

-- Fills the list from Roster.list (or made-up names, Debug.lua), sizes and shows
-- it. Out of combat only (WI:Refresh).
function Panel.Fill()
    local p = WI.db.profile
    local madeUp = ns.Debug.List()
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

    listed, filled = list, n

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
