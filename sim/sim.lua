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
}

-- Who listens to what: listeners["PLAYER_LOGIN"] = { frame1, frame2, ... }
local listeners = {}

-- Fake widgets (frames, textures, texts): they remember what the addon shows
-- and ignore the rest (size, position, colors...)
local Widget = {}   -- the methods every fake widget shares

local function noop() end

-- Real WoW methods that change nothing we check: they do nothing here
local IGNORED = {
    "SetSize", "SetPoint", "SetAllPoints", "SetClampedToScreen",
    "SetMovable", "EnableMouse", "RegisterForDrag", "StartMoving", "StopMovingOrSizing",
    "SetColorTexture", "SetStatusBarTexture", "SetStatusBarColor",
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

-- Widgets accept secrets: they reveal them to display them
function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:SetText(text) self.text = Reveal(text) end
function Widget:SetFormattedText(fmt, ...) self.text = string.format(fmt, RevealAll(...)) end
function Widget:SetMinMaxValues(min, max) self.min, self.max = Reveal(min), Reveal(max) end
function Widget:SetValue(value) self.value = Reveal(value) end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:CreateTexture() return NewWidget() end
function Widget:CreateFontString() return NewWidget() end

function CreateFrame(frameType, name, parent, template)
    local frame = NewWidget()
    if name then _G[name] = frame end   -- a named frame is also a global, like in WoW
    return frame
end

UIParent = NewWidget()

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
-- Fake game meter (C_DamageMeter): the game adds up the damage itself
----------------------------------------------------------------
local inCombat = false   -- in combat, the meter's numbers and names are secret
local fight = {}         -- the current fight: { name, class, total }, highest first
local duration = 0       -- seconds since the fight started
local reads = 0          -- how many times the addon read the meter

C_DamageMeter = {}

function C_DamageMeter.IsDamageMeterAvailable()
    return true, nil
end

-- Hides a value behind a secret, only in combat
local function HideInCombat(value)
    if inCombat then return MakeSecret(value) end
    return value
end

-- Builds a new session table at each call, like the game
function C_DamageMeter.GetCombatSessionFromType(sessionType, meterType)
    reads = reads + 1
    local sources = {}
    for i = 1, #fight do
        local actor = fight[i]
        sources[i] = {
            name = HideInCombat(actor.name),
            classFilename = actor.class,
            totalAmount = HideInCombat(actor.total),
            amountPerSecond = HideInCombat(duration > 0 and actor.total / duration or 0),
            isLocalPlayer = actor.name == UnitName("player"),
        }
    end
    return {
        combatSources = sources,
        maxAmount = HideInCombat(fight[1] and fight[1].total or 0),
        durationSeconds = HideInCombat(duration),
    }
end

-- Comparison for table.sort: highest total first
local function ByTotal(a, b)
    return a.total > b.total
end

-- One hit counted by the game's meter: it updates the fight and fires its event
local function Damage(name, class, amount)
    local actor
    for i = 1, #fight do
        if fight[i].name == name then actor = fight[i] end
    end
    if not actor then
        actor = { name = name, class = class, total = 0 }
        fight[#fight + 1] = actor
    end
    actor.total = actor.total + amount
    table.sort(fight, ByTotal)
    FireEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, 1)
end

----------------------------------------------------------------
-- Load the addon like WoW does
----------------------------------------------------------------
for line in io.lines(ADDON .. "/" .. ADDON .. ".toc") do
    line = line:gsub("\r", "")   -- strip Windows line endings
    if line ~= "" and line:sub(1, 1) ~= "#" then
        local path = ADDON .. "/" .. line:gsub("\\", "/")
        local chunk = assert(loadfile(path))   -- compile the file into a function
        chunk(ADDON, ns)                       -- call it with (name, ns): that's the "..."
    end
end

----------------------------------------------------------------
-- Scenario
----------------------------------------------------------------

-- Prints what the window shows: its title and every visible bar
local function DumpWindow()
    local window = MiniMeterWindow
    print("[" .. window.title.text .. "]")
    for i = 1, #window.bars do
        local bar = window.bars[i]
        if bar.shown then
            local fill = bar.max > 0 and bar.value / bar.max or 0
            print(string.format("  %-12s %-14s bar %3d%%", bar.left.text, bar.right.text, fill * 100))
        end
    end
end

FireEvent("PLAYER_LOGIN")

-- Combat: the window only gets secret values, and must still show them
inCombat = true
duration = 2
Damage("Tester", "MAGE", 1000)
Damage("Friend", "WARRIOR", 500)
TickTimers()
DumpWindow()

duration = 10
Damage("Friend", "WARRIOR", 1400)   -- Friend goes first
TickTimers()
DumpWindow()
inCombat = false

-- Nothing changed in the game's meter: the window must not read it again
TickTimers()
TickTimers()
print(reads .. " reads of the game's meter (expected: 2)")

-- The meter is reset: the window empties
fight = {}
FireEvent("DAMAGE_METER_RESET")
TickTimers()
DumpWindow()
