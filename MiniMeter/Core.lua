-- Core.lua: the heart of the addon
-- The game computes the meter itself (C_DamageMeter): we read it and show it

local addonName, ns = ...


-- Values of Blizzard's enums
ns.SESSION_CURRENT = 1	-- Enum.DamageMeterSessionType.Current: the fight in progress, or the last one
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
ns.view = nil			-- sessionID of the past fight shown, nil = the current fight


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


-- The settings saved between sessions, before the player changes them
local DEFAULTS = {
	mode = "damage",
	shown = true,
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

-- The game's meter was emptied: the past fights are gone, back to the current one
function events.DAMAGE_METER_RESET()
	ns.view = nil
	ns.dirty = true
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
