-- Modules/Damage.lua: damage done by each member of the group


local _, ns = ...


local format = string.format
local names = ns.names


local Damage = ns.NewModule("damage")


-- Adds one hit to its source's total, if the source is in our group
local function AddDamage(seg, srcGUID, srcName, srcFlags, amount)
	if srcFlags % 8 == 0 then return end	--  source is not mine, party or raid
	local data = seg.damage
	local total = data[srcGUID]
	if not total then	-- first hit of this actor in this segment
		total = 0
		names[srcGUID] = srcName
	end
	data[srcGUID] = total + amount
end


-- SWING_DAMAGE: the amount is the 12th value
local function OnSwingDamage(
	seg, timestamp, subevent, hideCaster,
	srcGUID, srcName, srcFlags, srcRaidFlags,
	dstGUID, dstName, dstFlags, dstRaidFlags,
	amount
)
	AddDamage(seg, srcGUID, srcName, srcFlags, amount)
end


-- SPELL_DAMAGE, SPELL_PERIODIC_DAMAGE, RANGE_DAMAGE: the amount is the 15th value
local function OnSpellDamage(
	seg, timestamp, subevent, hideCaster,
	srcGUID, srcName, srcFlags, srcRaidFlags,
	dstGUID, dstName, dstFlags, dstRaidFlags,
	spellId, spellName, spellSchool,
	amount
)
	AddDamage(seg, srcGUID, srcName, srcFlags, amount)
end


Damage.handlers.SWING_DAMAGE = OnSwingDamage
Damage.handlers.SPELL_DAMAGE = OnSpellDamage
Damage.handlers.SPELL_PERIODIC_DAMAGE = OnSpellDamage
Damage.handlers.RANGE_DAMAGE = OnSpellDamage


-- Print each actor's damage, highest first (temporary, until we have a window)
function Damage.Report(seg)
	local data = seg.damage
	local duration = seg.last - seg.first

	--  List the GUIDs, then sort them by damage
	local list = {}
	for guid in pairs(data) do
		list[#list + 1] = guid
	end
	table.sort(list, function(a, b) return data[a] > data[b] end)

	for i = 1, #list do
		local guid = list[i]
		local total = data[guid]
		local dps = duration > 0 and total / duration or 0
		print(format(" %d. %s: %d (%.1f DPS)", i, names[guid], total, dps))
	end
end
