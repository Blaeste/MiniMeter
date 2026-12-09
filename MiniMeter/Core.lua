-- Core.lua: the heart of the addon
-- The game computes the meter itself (C_DamageMeter): we read it and show it

local addonName, ns = ...


-- Values of Blizzard's enums
ns.SESSION_CURRENT = 1	-- Enum.DamageMeterSessionType.Current: the fight in progress, or the last one
ns.meterType = 0		-- Enum.DamageMeterType.DamageDone: what the window shows

ns.dirty = true			-- true = the game's meter changed since the window drew it
ns.view = nil			-- sessionID of the past fight shown, nil = the current fight


----------------------------------------------------------------
-- Game events
----------------------------------------------------------------
local events = {}		-- events.EVENT_NAME = function to call


function events.PLAYER_LOGIN()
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
