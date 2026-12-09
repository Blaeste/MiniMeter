-- sim.lua: a fake WoW to run the addon outside the game
-- Usage (from ~/Desktop/Addon): lua sim/sim.lua

local ADDON = "MiniMeter"
local ns = {}   -- the private table WoW gives to the addon

----------------------------------------------------------------
-- Secret values: in combat, the game gives the addon numbers and names it
-- can display but not read. Here a secret is a table that raises an error
-- on arithmetic, comparison, indexing or call, like in game.
-- Differences with the game: type() says "table", and string.format()
-- refuses it (the widgets accept it, and that's what the addon uses).
----------------------------------------------------------------
local Secret = {}   -- metatable of every fake secret, and the key of its real value

local function Forbidden()
    error("attempt to use a secret value (arithmetic, comparison, index or call)", 2)
end

Secret.__add, Secret.__sub, Secret.__mul, Secret.__div = Forbidden, Forbidden, Forbidden, Forbidden
Secret.__mod, Secret.__pow, Secret.__unm = Forbidden, Forbidden, Forbidden
Secret.__lt, Secret.__le, Secret.__index, Secret.__call = Forbidden, Forbidden, Forbidden, Forbidden

local function MakeSecret(value)
    return setmetatable({ [Secret] = value }, Secret)
end

-- The real value behind a secret (in game, only the widgets can do that)
local function Reveal(value)
    if getmetatable(value) == Secret then return rawget(value, Secret) end
    return value
end

-- Reveal() on every value of a list
local function RevealAll(...)
    if select("#", ...) == 0 then return end
    return Reveal((...)), RevealAll(select(2, ...))
end

-- Concatenation is allowed: it gives a secret string
function Secret.__concat(a, b)
    return MakeSecret(Reveal(a) .. Reveal(b))
end

function issecretvalue(value)
    return getmetatable(value) == Secret
end

-- The first line of the addon in the call stack, "file:line: ". A function that
-- ends with "return F(...)" is no longer in the stack (tail call): then it's the
-- line that called that function.
local function AddonLine()
    for level = 2, 30 do
        local info = debug.getinfo(level, "Sl")
        if not info then break end
        if info.short_src:sub(1, #ADDON + 1) == ADDON .. "/" then
            return info.short_src .. ":" .. info.currentline .. ": "
        end
    end
    return ""
end

----------------------------------------------------------------
-- Fake WoW API (global on purpose: the addon looks it up in the globals)
----------------------------------------------------------------
function GetBuildInfo()
    return "1.60.1", "00000", "Dec 9 2026", 16001
end

function UnitName(unit) return "Tester" end

RAID_CLASS_COLORS = {
    MAGE    = { r = 0.25, g = 0.78, b = 0.92 },
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    PRIEST  = { r = 1.00, g = 1.00, b = 1.00 },
}

-- A few spells, by spellID
local SPELLS = { [133] = "Fireball", [116] = "Frostbolt", [6603] = "Auto Attack", [2061] = "Flash Heal", [2139] = "Counterspell" }

-- Who listens to what: listeners["PLAYER_LOGIN"] = { frame1, frame2, ... }
local listeners = {}

-- Fake widgets (frames, textures, texts): they remember what the addon shows
-- and ignore the rest (size, position, colors...)
local Widget = {}   -- the methods every fake widget shares

local function noop() end

-- Real WoW methods that change nothing we check: they do nothing here
local IGNORED = {
    "SetSize", "SetAllPoints", "SetClampedToScreen",
    "SetMovable", "EnableMouse", "EnableMouseWheel", "RegisterForDrag", "StartMoving", "StopMovingOrSizing",
    "SetColorTexture", "SetStatusBarTexture", "SetStatusBarColor",
    "SetJustifyH", "SetWordWrap", "SetNormalFontObject", "SetHighlightFontObject",
}
for i = 1, #IGNORED do
    Widget[IGNORED[i]] = noop
end

-- Any other name with a capital letter is a typo, or a method the simulator
-- does not know yet: stop at the addon's line that uses it
local WidgetMeta = {
    __index = function(self, key)
        local method = Widget[key]
        if method then return method end
        if key:match("^%u") then
            error("unknown widget method '" .. key .. "' (typo, or add it to the simulator)", 2)
        end
    end,
}

local function NewWidget()
    return setmetatable({ scripts = {}, shown = true }, WidgetMeta)
end

function Widget:RegisterEvent(event)
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], self)
end

-- Script names WoW knows: any other name is an error, like in game
local SCRIPTS = {
    OnEvent = true, OnUpdate = true, OnClick = true, OnEnter = true, OnLeave = true,
    OnDragStart = true, OnDragStop = true, OnMouseDown = true, OnMouseUp = true,
    OnShow = true, OnHide = true, OnMouseWheel = true,
}

function Widget:SetScript(name, fn)
    if not SCRIPTS[name] then
        error("unknown script '" .. tostring(name) .. "' (WoW script names look like OnClick)", 2)
    end
    self.scripts[name] = fn
end

-- Widgets accept secrets: they reveal them to display them
function Widget:SetText(text) self.text = Reveal(text) end
function Widget:SetFormattedText(fmt, ...)
    local ok, text = pcall(string.format, fmt, RevealAll(...))
    if not ok then error(AddonLine() .. "SetFormattedText: " .. text, 0) end
    self.text = text
end
function Widget:SetMinMaxValues(min, max) self.min, self.max = Reveal(min), Reveal(max) end
function Widget:SetValue(value) self.value = Reveal(value) end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(shown) self.shown = shown and true or false end
function Widget:IsShown() return self.shown end
function Widget:IsMouseOver() return self.mouseOver == true end   -- set by the scenario

-- Position: the widget remembers its last SetPoint, and GetPoint gives it back
function Widget:SetPoint(...) self.point = { ... } end
function Widget:GetPoint() return unpack(self.point or {}) end
function Widget:ClearAllPoints() self.point = nil end
function Widget:CreateTexture() return NewWidget() end
function Widget:CreateFontString() return NewWidget() end

function CreateFrame(frameType, name, parent, template)
    local frame = NewWidget()
    if name then _G[name] = frame end   -- a named frame is also a global, like in WoW
    return frame
end

UIParent = NewWidget()

-- Slash commands: the addon puts its function in SlashCmdList.NAME
SlashCmdList = {}

-- Fake timers: TickTimers() runs every ticker once, as if its interval had passed
local tickers = {}
C_Timer = {}

function C_Timer.NewTicker(interval, callback)
    local ticker = { interval = interval, callback = callback }
    tickers[#tickers + 1] = ticker
    return ticker
end

local function TickTimers()
    for i = 1, #tickers do
        tickers[i].callback(tickers[i])
    end
end

-- Sends an event to every frame that listens to it
local function FireEvent(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        local frame = list[i]
        local handler = frame.scripts.OnEvent
        if handler then handler(frame, event, ...) end
    end
end

----------------------------------------------------------------
-- Fake game meter (C_DamageMeter): the game adds up the damage itself,
-- keeps the finished fights, each with its own sessionID, and the overall total
----------------------------------------------------------------
local SESSION_OVERALL, SESSION_CURRENT = 0, 1   -- Enum.DamageMeterSessionType

local inCombat = false   -- in combat, the meter's numbers and names are secret
local current            -- the fight in progress, or the last one: { name, actors, duration }
local overall            -- everything since the last reset, counted like a fight
local past = {}          -- the finished fights the game keeps, oldest first (+ id)
local nextID = 1         -- sessionID of the next finished fight
local reads = 0          -- how many times the addon read a fight

-- A fight: its actors for each meter type, byType[type] = { { name, class, total }, ... }, highest first
local function NewFight(name)
    return { name = name, byType = {}, duration = 0 }
end
current = NewFight("Current")
overall = NewFight("Overall")

-- Like the game, an argument of the wrong type is an error
local function CheckNumber(value, n, fname)
    if type(value) ~= "number" then
        error(AddonLine() .. string.format("bad argument #%d to '%s' (number expected, got %s)", n, fname, type(value)), 0)
    end
end

-- A secret passed to the game's functions: the simulator refuses it. In game, the
-- documentation says these functions take secrets only from Blizzard's own code.
local function CheckNotSecret(value, n, fname)
    if issecretvalue(value) then
        error(AddonLine() .. string.format("bad argument #%d to '%s' (secret value: test it with issecretvalue first)", n, fname), 0)
    end
end

C_Spell = {}

-- The name of a spell, nil for an unknown spellID
function C_Spell.GetSpellName(spellID)
    CheckNotSecret(spellID, 1, "GetSpellName")
    CheckNumber(spellID, 1, "GetSpellName")
    return SPELLS[spellID]
end

C_DamageMeter = {}

function C_DamageMeter.IsDamageMeterAvailable()
    return true, nil
end

-- Hides a value behind a secret, only in combat
local function HideInCombat(value)
    if inCombat then return MakeSecret(value) end
    return value
end

-- Builds a new session table from a fight at each call, like the game
local function BuildSession(fight, meterType)
    reads = reads + 1
    local actors = fight.byType[meterType] or {}
    local sources = {}
    for i = 1, #actors do
        local actor = actors[i]
        sources[i] = {
            sourceGUID = HideInCombat(actor.guid),
            name = HideInCombat(actor.name),
            classFilename = actor.class,
            totalAmount = HideInCombat(actor.total),
            amountPerSecond = HideInCombat(fight.duration > 0 and actor.total / fight.duration or 0),
            isLocalPlayer = actor.name == UnitName("player"),
        }
    end
    return {
        combatSources = sources,
        maxAmount = HideInCombat(actors[1] and actors[1].total or 0),
        durationSeconds = HideInCombat(fight.duration),
    }
end

function C_DamageMeter.GetCombatSessionFromType(sessionType, meterType)
    CheckNumber(sessionType, 1, "GetCombatSessionFromType")
    CheckNumber(meterType, 2, "GetCombatSessionFromType")
    if sessionType == SESSION_OVERALL then return BuildSession(overall, meterType) end
    if sessionType == SESSION_CURRENT then return BuildSession(current, meterType) end
    error("session type " .. sessionType .. " is not simulated (0 = Overall, 1 = Current)", 2)
end

function C_DamageMeter.GetCombatSessionFromID(sessionID, meterType)
    CheckNumber(sessionID, 1, "GetCombatSessionFromID")
    CheckNumber(meterType, 2, "GetCombatSessionFromID")
    for i = 1, #past do
        if past[i].id == sessionID then return BuildSession(past[i], meterType) end
    end
end

-- Builds the spells of one player of a fight, like the game: a new table at each call
local function BuildSessionSource(fight, meterType, guid)
    reads = reads + 1
    local actor
    for _, a in ipairs(fight.byType[meterType] or {}) do
        if a.guid == guid then actor = a end
    end
    local spells = {}
    local list = actor and actor.spells or {}
    for i = 1, #list do
        local spell = list[i]
        spells[i] = {
            spellID = HideInCombat(spell.spellID),
            totalAmount = HideInCombat(spell.total),
            amountPerSecond = HideInCombat(fight.duration > 0 and spell.total / fight.duration or 0),
        }
    end
    return {
        combatSpells = spells,
        maxAmount = HideInCombat(list[1] and list[1].total or 0),
        totalAmount = HideInCombat(actor and actor.total or 0),
    }
end

function C_DamageMeter.GetCombatSessionSourceFromType(sessionType, meterType, guid)
    CheckNumber(sessionType, 1, "GetCombatSessionSourceFromType")
    CheckNumber(meterType, 2, "GetCombatSessionSourceFromType")
    CheckNotSecret(guid, 3, "GetCombatSessionSourceFromType")
    if sessionType == SESSION_OVERALL then return BuildSessionSource(overall, meterType, guid) end
    if sessionType == SESSION_CURRENT then return BuildSessionSource(current, meterType, guid) end
    error("session type " .. sessionType .. " is not simulated (0 = Overall, 1 = Current)", 2)
end

function C_DamageMeter.GetCombatSessionSourceFromID(sessionID, meterType, guid)
    CheckNumber(sessionID, 1, "GetCombatSessionSourceFromID")
    CheckNumber(meterType, 2, "GetCombatSessionSourceFromID")
    CheckNotSecret(guid, 3, "GetCombatSessionSourceFromID")
    for i = 1, #past do
        if past[i].id == sessionID then return BuildSessionSource(past[i], meterType, guid) end
    end
end

-- The finished fights: their sessionID is never secret, their name is in combat
function C_DamageMeter.GetAvailableCombatSessions()
    local list = {}
    for i = 1, #past do
        list[i] = { sessionID = past[i].id, name = HideInCombat(past[i].name), durationSeconds = past[i].duration }
    end
    return list
end

function C_DamageMeter.ResetAllCombatSessions()
    current = NewFight("Current")
    overall = NewFight("Overall")
    past = {}
    FireEvent("DAMAGE_METER_RESET")
end

-- Comparison for table.sort: highest total first
local function ByTotal(a, b)
    return a.total > b.total
end

-- Adds an amount to a player of a fight and to one of their spells, and keeps
-- the players and the spells sorted
local function AddTo(fight, meterType, name, class, amount, spellID)
    local actors = fight.byType[meterType]
    if not actors then
        actors = {}
        fight.byType[meterType] = actors
    end
    local actor
    for i = 1, #actors do
        if actors[i].name == name then actor = actors[i] end
    end
    if not actor then
        actor = { name = name, class = class, total = 0, guid = "Player-1-" .. name, spells = {} }
        actors[#actors + 1] = actor
    end
    actor.total = actor.total + amount
    table.sort(actors, ByTotal)

    local spell
    for i = 1, #actor.spells do
        if actor.spells[i].spellID == spellID then spell = actor.spells[i] end
    end
    if not spell then
        spell = { spellID = spellID, total = 0 }
        actor.spells[#actor.spells + 1] = spell
    end
    spell.total = spell.total + amount
    table.sort(actor.spells, ByTotal)
end

-- One amount counted by the game's meter: it updates the fight and the
-- overall total, and fires its event
local function Count(meterType, name, class, amount, spellID)
    AddTo(current, meterType, name, class, amount, spellID)
    AddTo(overall, meterType, name, class, amount, spellID)
    FireEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", meterType, 1)
end

-- Without a spellID: an auto attack, a Flash Heal, a Counterspell
local function Damage(name, class, amount, spellID)  Count(0, name, class, amount, spellID or 6603) end
local function Heal(name, class, amount, spellID)    Count(2, name, class, amount, spellID or 2061) end
local function Interrupt(name, class)                Count(5, name, class, 1, 2139) end

-- A new fight starts: the current session starts again from zero
local function StartFight(name)
    current = NewFight(name)
    inCombat = true
    FireEvent("PLAYER_REGEN_DISABLED")   -- the player enters combat
    FireEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED")
end

-- The fight ends: the game keeps it in its list, and still shows it as the current one
local function EndFight(duration)
    current.duration = duration
    overall.duration = overall.duration + duration   -- the total counts the time in combat
    current.id = nextID
    nextID = nextID + 1
    past[#past + 1] = current
    inCombat = false
    FireEvent("PLAYER_REGEN_ENABLED")    -- the player leaves combat
    FireEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, current.id)
end

----------------------------------------------------------------
-- Load the addon like WoW does
----------------------------------------------------------------
local TOC = ADDON .. "/" .. ADDON .. ".toc"
local baseline   -- the globals that exist before the addon is loaded: the fake WoW

-- Runs every file of the .toc, gives back the saved variables, then logs in
local function LoadAddon(saved)
    if not baseline then
        baseline = {}
        for key in pairs(_G) do baseline[key] = true end
    end
    for line in io.lines(TOC) do
        line = line:gsub("\r", "")   -- strip Windows line endings
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local path = ADDON .. "/" .. line:gsub("\\", "/")
            local chunk = assert(loadfile(path))   -- compile the file into a function
            chunk(ADDON, ns)                       -- call it with (name, ns): that's the "..."
        end
    end
    -- After the files, the game sets the saved variables read from the disk
    for name, value in pairs(saved or {}) do
        _G[name] = value
    end
    FireEvent("PLAYER_LOGIN")
end

-- The names listed after "## SavedVariables:" in the .toc
local function SavedVariableNames()
    local names = {}
    for line in io.lines(TOC) do
        local list = line:match("^## SavedVariables:%s*(.-)%s*$")
        if list then
            for name in list:gmatch("[^,%s]+") do names[#names + 1] = name end
        end
    end
    return names
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, v in pairs(value) do copy[key] = Copy(v) end
    return copy
end

local function Wipe(t)
    for key in pairs(t) do t[key] = nil end
end

-- Like /reload: the game writes the saved variables to the disk, forgets
-- everything the addon created, then loads it again
local function Reload()
    local saved = {}
    for _, name in ipairs(SavedVariableNames()) do
        saved[name] = Copy(_G[name])
    end
    for key in pairs(_G) do
        if not baseline[key] then _G[key] = nil end   -- the addon's globals
    end
    Wipe(listeners)
    Wipe(tickers)
    Wipe(SlashCmdList)
    ns = {}
    LoadAddon(saved)
end

----------------------------------------------------------------
-- Scenario
----------------------------------------------------------------

-- Prints what the window shows: its title and every visible bar
local function DumpWindow()
    local window = MiniMeterWindow
    if not window.shown then
        print("[window hidden]")
        return
    end
    print("[" .. tostring(window.title.text) .. "]")   -- nil: never drawn yet
    for i = 1, #window.bars do
        local bar = window.bars[i]
        if bar.shown then
            local fill = bar.max > 0 and bar.value / bar.max or 0
            print(string.format("  %-12s %-14s bar %3d%%", bar.left.text, bar.right.text, fill * 100))
        end
    end
end

-- Compares what the scenario got with what it expects, and counts the failures
local failures = 0
local function Check(what, got, expected)
    if got ~= expected then
        failures = failures + 1
        print(string.format("  FAIL %s: got %s, expected %s", what, tostring(got), tostring(expected)))
    end
end

-- Checks the title of the window, the name on its first bar (nil = no bar shown),
-- and, if given, the text on the right of the first bar
local function CheckWindow(title, firstBar, firstRight)
    local window = MiniMeterWindow
    Check("title", window.title.text, title)
    local bar = window.bars[1]
    local shown = bar and bar.shown
    Check("first bar", shown and bar.left.text or nil, firstBar)
    if firstRight ~= nil then
        Check("first bar, right", shown and bar.right.text or nil, firstRight)
    end
end

-- Clicks a button of the window, then lets the window refresh
local function Click(name)
    local button = MiniMeterWindow[name]
    assert(button, "the window has no " .. name)
    button.scripts.OnClick(button, "LeftButton", false)
    TickTimers()
end

-- Turns the mouse wheel over the window (1 = up, -1 = down), then lets the window refresh
local function Wheel(delta)
    print(delta > 0 and "-- wheel up" or "-- wheel down")
    local handler = MiniMeterWindow.scripts.OnMouseWheel
    assert(handler, "the window has no OnMouseWheel script")
    handler(MiniMeterWindow, delta)
    TickTimers()
end

-- Right-clicks the window with the mouse over bar i (nil = not over a bar),
-- then lets the window refresh
local function RightClick(i)
    print(i and ("-- right-click on bar " .. i) or "-- right-click")
    local window = MiniMeterWindow
    local handler = window.scripts.OnMouseUp
    assert(handler, "the window has no OnMouseUp script")
    local bar = i and window.bars[i]
    if bar then bar.mouseOver = true end
    handler(window, "RightButton")
    if bar then bar.mouseOver = false end
    TickTimers()
end

-- Types a slash command like "/mm healing", then lets the window refresh.
-- The game finds the command in the SLASH_NAME1, SLASH_NAME2... globals,
-- and calls SlashCmdList.NAME with the rest of the line.
local function Slash(line)
    print("> " .. line)
    local command, rest = line:match("^(%S+)%s*(.*)$")
    for name, handler in pairs(SlashCmdList) do
        for i = 1, 9 do
            if _G["SLASH_" .. name .. i] == command then
                handler(rest)
                TickTimers()
                return
            end
        end
    end
    error("unknown slash command " .. command)
end

-- First session: nothing saved yet
LoadAddon()
Check("first session: mode saved", MiniMeterDB.mode, "damage")
Check("first session: shown saved", MiniMeterDB.shown, true)

-- Fight 1, then fight 2: in combat, the window only gets secret values
StartFight("Training Dummy")
Damage("Tester", "MAGE", 600, 133)   -- Fireball
Damage("Tester", "MAGE", 400, 116)   -- Frostbolt
Damage("Friend", "WARRIOR", 500)
EndFight(5)

StartFight("Hogger")
Damage("Tester", "MAGE", 500, 133)
Damage("Tester", "MAGE", 300, 116)
Damage("Friend", "WARRIOR", 2000)
Heal("Healer", "PRIEST", 1200)
Interrupt("Tester", "MAGE")
Interrupt("Friend", "WARRIOR")
Interrupt("Friend", "WARRIOR")
current.duration = 4   -- 4 seconds into the fight
TickTimers()
DumpWindow()
CheckWindow("Damage: Current", "1. Friend", "2000 (500.0)")
EndFight(10)

-- Nothing changed in the game's meter: the window must not read it again
TickTimers()
local before = reads
TickTimers()
TickTimers()
print(reads - before .. " reads while nothing changed (expected: 0)")
Check("reads while nothing changed", reads - before, 0)

print("-- < < < : back to the oldest fight, the third click does nothing")
Click("prevButton")
Click("prevButton")
Click("prevButton")
DumpWindow()
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- > > : back to the current fight")
Click("nextButton")
Click("nextButton")
DumpWindow()
CheckWindow("Damage: Current", "1. Friend")

print("-- > > : the overall total of both fights, the second click does nothing")
Click("nextButton")
Click("nextButton")
DumpWindow()
CheckWindow("Damage: Overall", "1. Friend", "2500 (166.7)")

Wheel(1)    -- up: the fight before, the current one
CheckWindow("Damage: Current", "1. Friend")
Wheel(-1)   -- down: the overall total again
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")
CheckWindow("Damage: Current", "1. Friend")
Slash("/mm overall")
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")

print("-- spells: right-click on Tester's bar, the second one")
RightClick(2)
DumpWindow()
CheckWindow("Tester: Current", "1. Fireball", "500 (50.0)")
Click("prevButton")   -- the same player, in the fights before
Click("prevButton")
DumpWindow()
CheckWindow("Tester: Training Dummy (1/2)", "1. Fireball", "600 (120.0)")
Slash("/mm overall")
CheckWindow("Tester: Overall", "1. Fireball", "1100 (73.3)")
RightClick()          -- anywhere: back to the players
CheckWindow("Damage: Overall", "1. Friend")
RightClick()          -- not on a bar: nothing happens
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")

print("-- modes: healing, then interrupts (no amount per second)")
Slash("/mm healing")
DumpWindow()
CheckWindow("Healing: Current", "1. Healer", "1200 (120.0)")
Slash("/mm interrupts")
DumpWindow()
CheckWindow("Interrupts: Current", "1. Friend", "2")
Slash("/mm what")   -- unknown word: the help, and the mode doesn't change
CheckWindow("Interrupts: Current", "1. Friend")
Slash("/mm DAMAGE")   -- capitals work too
CheckWindow("Damage: Current", "1. Friend")

print("-- fight 3 starts while Tester's spells in fight 1 are shown:")
print("-- back to the players, and the window stays on fight 1")
Click("prevButton")
Click("prevButton")
RightClick(1)
CheckWindow("Tester: Training Dummy (1/2)", "1. Fireball")
StartFight("Ragnaros")
Damage("Tester", "MAGE", 300, 133)
TickTimers()
DumpWindow()
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- right-click in combat: the game hides who it is, nothing happens")
RightClick(1)
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- /mm overall during fight 3: the total adds it live")
Slash("/mm overall")
CheckWindow("Damage: Overall", "1. Friend")   -- Friend 2500, Tester 2100
Damage("Tester", "MAGE", 500, 133)
TickTimers()
DumpWindow()
CheckWindow("Damage: Overall", "1. Tester", "2600 (173.3)")

print("-- Reset: everything is emptied, back to the current fight")
Click("resetButton")
DumpWindow()
CheckWindow("Damage: Current", nil)
Slash("/mm overall")
CheckWindow("Damage: Overall", nil)   -- the total too
Slash("/mm current")

print("-- hide, show, and the window's position")
Slash("/mm healing")
local window = MiniMeterWindow
window.point = { "TOPLEFT", UIParent, "TOPLEFT", 100, -50 }   -- the player drags the window there
window.scripts.OnDragStop(window)
Check("position saved", MiniMeterDB.point, "TOPLEFT")
Check("position saved, x", MiniMeterDB.x, 100)

Slash("/mm hide")
DumpWindow()
Check("hidden", window.shown, false)
before = reads
Heal("Healer", "PRIEST", 400)   -- the meter changes while the window is hidden
TickTimers()
Check("reads while hidden", reads - before, 0)
Slash("/mm")   -- no word: show or hide
DumpWindow()
Check("shown again", window.shown, true)
CheckWindow("Healing: Current", "1. Healer")
Slash("/mm hide")

print("-- /reload: the settings come back")
Reload()
window = MiniMeterWindow
DumpWindow()
Check("after /reload: hidden", window.shown, false)
local point, _, relativePoint, x, y = window:GetPoint()
Check("after /reload: position", string.format("%s %s %d %d", tostring(point), tostring(relativePoint), x or 0, y or 0), "TOPLEFT TOPLEFT 100 -50")
Slash("/mm show")
DumpWindow()
CheckWindow("Healing: Current", "1. Healer")

print(failures == 0 and "All checks passed" or failures .. " check(s) failed")
