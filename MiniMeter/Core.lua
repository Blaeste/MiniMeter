-- Core.lua: the heart of the addon


local addonName, ns = ...


-- API functions copied into locals (faster lookups)
local CombatLogGetCurrentEventInfo = CombatLogGetCurrentEventInfo

ns.modules = {}		-- every module, in load order
ns.names = {}		-- names[guid] = name of every actor seen in a combat


-- Creates a module and adds it to the list
function ns.NewModule(name)
	local module = { name = name, handlers = {} }
	ns.modules[#ns.modules + 1] = module
	return module
end


----------------------------------------------------------------
-- Combat log
----------------------------------------------------------------
local handlers = {}		-- handlers.SUBEVENT = { function, function, ... }


-- Fills the dispatch table with the handlers of every module
local function BuildHandlers()
	for i = 1, #ns.modules do
		for subevent, fn in pairs(ns.modules[i].handlers) do
			local list = handlers[subevent]
			if not list then
				list = {}
				handlers[subevent] = list
			end
			list[#list + 1] = fn
		end
	end
end


-- Sends one combat log event to every handler of its subevent
local function Dispatch(
	timestamp, subevent, hideCaster,
	srcGUID, srcName, srcFlags, srcRaidFlags,
	dstGUID, dstName, dstFlags, dstRaidFlags,
	...
)
	local list = handlers[subevent]
	if not list then return end

	-- Nobody from our group involved: ignore the event.
	-- The 3 lowest bits of the flags mean: mine (1), party (2), raid (4).
	if srcFlags % 8 == 0 and dstFlags % 8 == 0 then return end

	local seg = ns.current or ns.StartSegment(timestamp)
	seg.last = timestamp

	for i = 1, #list do
		list[i](
			seg, timestamp, subevent, hideCaster,
			srcGUID, srcName, srcFlags, srcRaidFlags,
			dstGUID, dstName, dstFlags, dstRaidFlags,
			...
		)
	end
end


----------------------------------------------------------------
-- Game events
----------------------------------------------------------------
local events = {}		-- events.EVENT_NAME = function to call


function events.PLAYER_LOGIN()
	ns.playerGUID = UnitGUID("player")
	BuildHandlers()
	print("|cff33ff99" .. addonName .. "|r loaded. Hello " .. UnitName("player") .. "!")
end

function events.PLAYER_REGEN_ENABLED()
	ns.EndSegment()
end

function events.COMBAT_LOG_EVENT_UNFILTERED()
	Dispatch(CombatLogGetCurrentEventInfo())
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
