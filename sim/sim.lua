-- sim.lua: a fake WoW to run the addon outside the game
-- Usage (from ~/Desktop/Addon): lua sim/sim.lua

local ADDON = "MiniMeter"
local ns = {}   -- the private table WoW gives to the addon

----------------------------------------------------------------
-- Fake WoW API (global on purpose: the addon looks it up in the globals)
----------------------------------------------------------------
function GetBuildInfo()
    return "1.15.7", "00000", "Dec 7 2026", 11507
end

local now = 0   -- fake clock: the scenario moves time forward
function GetTime() return now end

function UnitName(unit) return "Tester" end
function UnitGUID(unit) return "Player-0000-00000001" end

-- Who listens to what: listeners["PLAYER_LOGIN"] = { frame1, frame2, ... }
local listeners = {}

-- Fake widgets (frames, textures, texts): they remember what the addon shows
-- and ignore the rest (size, position, colors...)
local Widget = {}   -- the methods every fake widget shares

local function noop() end

local WidgetMeta = {
    __index = function(self, key)
        local method = Widget[key]
        if method then return method end
        -- WoW methods start with a capital letter: the ones we did not write do nothing
        if key:match("^%u") then return noop end
    end,
}

local function NewWidget()
    return setmetatable({ scripts = {}, shown = true }, WidgetMeta)
end

function Widget:RegisterEvent(event)
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], self)
end

function Widget:SetScript(name, fn) self.scripts[name] = fn end
function Widget:SetText(text) self.text = text end
function Widget:SetValue(value) self.value = value end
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

-- wipe(t) empties a table and keeps it (WoW has it, plain Lua does not)
function wipe(t)
    for key in pairs(t) do t[key] = nil end
    return t
end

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

-- Fake combat log: the values of the current event, and how many there are
local cleuArgs, cleuCount = {}, 0

function CombatLogGetCurrentEventInfo()
    return unpack(cleuArgs, 1, cleuCount)
end

-- Stores the values of the next combat log event (without creating a table)
local function SetCombatLog(...)
    cleuCount = select("#", ...)
    for i = 1, cleuCount do
        cleuArgs[i] = select(i, ...)
    end
end

-- Stores a combat log event, then fires it
local function FireCombatLog(...)
    SetCombatLog(...)
    FireEvent("COMBAT_LOG_EVENT_UNFILTERED")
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
local PLAYER   = UnitGUID("player")
local FRIEND   = "Player-0000-00000002"
local STRANGER = "Player-0000-00000003"
local MOB      = "Creature-0-0000-0000-00000-12345-0000000001"

-- Flags: who is who (lesson 5 explains the bits)
local ME, PARTY, OUTSIDER, HOSTILE_NPC = 0x511, 0x512, 0x518, 0xa48

-- A melee hit: no spell info, the amount comes right away
local function Swing(srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, amount)
    FireCombatLog(now, "SWING_DAMAGE", false,
        srcGUID, srcName, srcFlags, 0,
        dstGUID, dstName, dstFlags, 0,
        amount, -1, 1, nil, nil, nil, false, false, false, false)
end

-- A spell hit: spellId, spellName and spellSchool come before the amount
local function Spell(srcGUID, srcName, srcFlags, dstGUID, dstName, dstFlags, spellId, spellName, amount)
    FireCombatLog(now, "SPELL_DAMAGE", false,
        srcGUID, srcName, srcFlags, 0,
        dstGUID, dstName, dstFlags, 0,
        spellId, spellName, 4,
        amount, -1, 4, nil, nil, nil, false, false, false, false)
end

local function MySpell(amount)       Spell(PLAYER, "Tester", ME, MOB, "Training Dummy", HOSTILE_NPC, 133, "Fireball", amount) end
local function MySwing(amount)       Swing(PLAYER, "Tester", ME, MOB, "Training Dummy", HOSTILE_NPC, amount) end
local function FriendSwing(amount)   Swing(FRIEND, "Friend", PARTY, MOB, "Training Dummy", HOSTILE_NPC, amount) end
local function StrangerSwing(amount) Swing(STRANGER, "Stranger", OUTSIDER, MOB, "Training Dummy", HOSTILE_NPC, amount) end
local function MobHitsMe(amount)     Swing(MOB, "Training Dummy", HOSTILE_NPC, PLAYER, "Tester", ME, amount) end

-- Prints what the window shows: its title and every visible bar
local function DumpWindow()
    local window = MiniMeterWindow
    print("[" .. window.title.text .. "]")
    for i = 1, #window.bars do
        local bar = window.bars[i]
        if bar.shown then
            print(string.format("  %-12s %-14s bar %3d%%", bar.left.text, bar.right.text, bar.value * 100))
        end
    end
end

FireEvent("PLAYER_LOGIN")

-- Combat 1: the player and a party member fight a mob
now = 100
MySpell(1000)
now = 101
MySwing(250)
FriendSwing(500)
MobHitsMe(300)         -- damage taken, not damage done: not counted
StrangerSwing(9999)    -- a player outside our group: ignored
now = 105
MySpell(1500)
TickTimers()
DumpWindow()
now = 110
FriendSwing(700)
FireEvent("PLAYER_REGEN_ENABLED")
TickTimers()
DumpWindow()

-- Combat 2
now = 200
FriendSwing(400)
now = 204
MySwing(600)
FireEvent("PLAYER_REGEN_ENABLED")
TickTimers()
DumpWindow()

print(#ns.history .. " combats in history")

----------------------------------------------------------------
-- Benchmark: how much does one combat log event cost?
----------------------------------------------------------------
local function Benchmark(n)
    SetCombatLog(now, "SPELL_DAMAGE", false,
        PLAYER, "Tester", 0x511, 0,
        MOB, "Training Dummy", 0xa48, 0,
        133, "Fireball", 4,
        100, -1, 4, nil, nil, nil, false, false, false, false)

    -- 1. Speed, with the garbage collector working normally, like in game
    collectgarbage("collect")
    local t0 = os.clock()
    for i = 1, n do
        FireEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end
    collectgarbage("collect")   -- also count the time to clean up our garbage
    local elapsed = os.clock() - t0

    -- 2. Memory, with the garbage collector stopped: every byte allocated stays visible
    collectgarbage("stop")
    local mem0 = collectgarbage("count")
    for i = 1, n do
        FireEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end
    local garbage = collectgarbage("count") - mem0
    collectgarbage("restart")

    print(string.format("%d events: %.3f us/event, %.1f KB allocated",
        n, elapsed / n * 1e6, garbage))
end

Benchmark(1000000)
