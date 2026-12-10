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


-- After each loading screen: login, /reload, entering or leaving an instance.
-- In an instance we were not in last time, offer to reset the meter, so that the
-- overall total starts with it.
function events.PLAYER_ENTERING_WORLD()
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType == "none" then return end
	if instanceID == ns.db.lastInstance then return end
	ns.db.lastInstance = instanceID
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
