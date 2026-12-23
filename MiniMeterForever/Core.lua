-- Core.lua: the heart of the addon
-- The game computes the meter itself (C_DamageMeter): we read it and show it

local addonName, ns = ...


-- Values of Blizzard's enums
ns.SESSION_CURRENT = 1	-- Enum.DamageMeterSessionType.Current: the fight in progress, or the last one
ns.SESSION_OVERALL = 0	-- Enum.DamageMeterSessionType.Overall: everything since the last reset

ns.MODES = {
	{ key = "damage",		label = "Damage",		type = 0,	perSecond = true },
	{ key = "healing",		label = "Healing",		type = 2,	perSecond = true },
	{ key = "absorbs",		label = "Absorbs",		type = 4,	perSecond = true },
	{ key = "interrupts",	label = "Interrupts",	type = 5 },
	{ key = "dispels",		label = "Dispels",		type = 6 },
	{ key = "taken",		label = "Taken",		type = 7,	perSecond = true },
}
ns.mode = ns.MODES[1]

ns.dirty = true			-- true = the game's meter changed since the window drew it
ns.view = nil			-- the fight shown: a sessionID, nil = the current fight, ns.OVERALL = the total
ns.OVERALL = "overall"	-- a string: it can't be mistaken for a sessionID, which is a number
ns.sourceGUID = nil		-- the player whose spells are shown, nil = the players
ns.sourceName = nil		-- their name, for the title
ns.sourceClass = nil	-- their class, for the color of the bars


----------------------------------------------------------------
-- Modes and settings
----------------------------------------------------------------

-- Shows the mode with this key, and remembers it. Returns false for an unknown key.
function ns.SetMode(key)
	for i = 1, #ns.MODES do
		local mode = ns.MODES[i]
		if mode.key == key then
			ns.mode = mode
			ns.db.mode = key
			ns.dirty = true
			return true
		end
	end
	return false
end


-- The mode after the current one, back to the first after the last.
-- Used by the window's Mode button and the minimap button's right-click.
function ns.NextMode()
	for i = 1, #ns.MODES do
		if ns.MODES[i] == ns.mode then
			local after = ns.MODES[i + 1] or ns.MODES[1]
			ns.SetMode(after.key)
			return
		end
	end
end


-- Shows a fight: a sessionID, nil = the current fight, ns.OVERALL = the overall total
function ns.SetView(view)
	ns.view = view
	ns.dirty = true
end


-- Shows the spells of a player (their GUID, name and class), or the players (nil)
function ns.SetSource(guid, name, class)
	ns.sourceGUID, ns.sourceName, ns.sourceClass = guid, name, class
	ns.dirty = true
end


-- The settings saved between sessions, before the player changes them
local DEFAULTS = {
	mode = "damage",
	shown = true,
	glow = 2,			-- the dark glow around the text, 0 to 4 (see ns.SetGlow)
	scale = 100,		-- the size of the whole window, in % (see ns.SetScale)
	locked = false,		-- the mouse can't move nor resize the window (see ns.SetLocked)
	autoHide = false,	-- the window only shows during the fights (see ns.SetAutoHide)
	-- lastInstance has no default: nil until the first instance
}


----------------------------------------------------------------
-- Game events
----------------------------------------------------------------
local events = {}		-- events.EVENT_NAME = function to call


function events.PLAYER_LOGIN()
	-- The game has loaded MiniMeterDB from the disk (nil the first time):
	-- add the settings that are missing
	MiniMeterDB = MiniMeterDB or {}
	for key, value in pairs(DEFAULTS) do
		if MiniMeterDB[key] == nil then
			MiniMeterDB[key] = value
		end
	end
	ns.db = MiniMeterDB

	if not ns.SetMode(ns.db.mode) then	-- a mode that no longer exists
		ns.SetMode("damage")
	end
	ns.RestoreWindow()

	print("|cff33ff99" .. addonName .. "|r loaded. Hello " .. UnitName("player") .. "!")

	-- The game can refuse its meter: the reason comes as a second value
	local available, reason = C_DamageMeter.IsDamageMeterAvailable()
	if not available then
		print("|cff33ff99" .. addonName .. "|r: the game's meter is unavailable: " .. tostring(reason))
	end
end


-- The game's meter changed: the window redraws at its next refresh
local function MarkDirty()
	ns.dirty = true
end


events.DAMAGE_METER_COMBAT_SESSION_UPDATED = MarkDirty
events.DAMAGE_METER_CURRENT_SESSION_UPDATED = MarkDirty

-- The game's meter was emptied: the past fights are gone, back to the players of the current one
function events.DAMAGE_METER_RESET()
	ns.SetView(nil)
	ns.SetSource(nil)
end


-- A fight starts: back to the players, the bars to watch during a fight.
-- (In combat, the game may hide the spells' IDs, and so their names.)
function events.PLAYER_REGEN_DISABLED()
	ns.SetSource(nil)
end


-- A fight ends: the amounts are no longer secret. Redraw, for the %
events.PLAYER_REGEN_ENABLED = MarkDirty


-- The question asked in a new instance.
StaticPopupDialogs.MINIMETER_RESET = {
	text = "MiniMeter: you entered %s.\nReset the meter?",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		C_DamageMeter.ResetAllCombatSessions()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
	preferredIndex = 3,
}


-- Back in the same instance sooner than this, with no reset in between, is the
-- same run: a corpse run, a trip out to repair. Later, it's a new run.
local SAME_RUN_TIME = 300		-- seconds

local inInstanceID		-- the instance we are in, nil in the open world
local leftAt			-- GetTime() when we last left an instance
local resetSeen = false	-- the game said an instance was reset, since we left

-- The game's message when an instance is reset ("%s has been reset."), as a
-- pattern: the special characters escaped, the %s turned into "anything"
local RESET_PATTERN
if INSTANCE_RESET_SUCCESS then
	RESET_PATTERN = "^" .. INSTANCE_RESET_SUCCESS:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", ".+") .. "$"
end

-- A message of the game in the chat: an instance was reset? Then the next time
-- we enter it, it's a new run.
function events.CHAT_MSG_SYSTEM(text)
	if not RESET_PATTERN or issecretvalue(text) then return end
	if text:match(RESET_PATTERN) then
		resetSeen = true
	end
end


-- After each loading screen: login, /reload, entering or leaving an instance.
-- When a new run starts, offer to reset the meter, so that the overall total
-- starts with it. A new run: another instance than last time, or the same one
-- after it was reset, or after SAME_RUN_TIME away from it.
function events.PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType == "none" then
		if inInstanceID then
			leftAt = GetTime()		-- we just left an instance
		end
		inInstanceID = nil
		return
	end

	-- A loading screen inside the same instance (a teleporter), or a /reload: same run
	local wasHere = inInstanceID == instanceID
	inInstanceID = instanceID
	if wasHere or isReloadingUi then return end

	if instanceID == ns.db.lastInstance and not resetSeen then
		-- Logged in inside it (a disconnection), or back soon: same run
		if isInitialLogin then return end
		if leftAt and GetTime() - leftAt < SAME_RUN_TIME then return end
	end

	ns.db.lastInstance = instanceID
	resetSeen = false
	if #C_DamageMeter.GetAvailableCombatSessions() == 0 then return end
	StaticPopup_Show("MINIMETER_RESET", name)
end

-- The frame that receives the events
local frame = CreateFrame("Frame")

frame:SetScript("OnEvent", function(self, event, ...)
	events[event](...)
end)


-- Register every event that has a handler
for event in pairs(events) do
	frame:RegisterEvent(event)
end
