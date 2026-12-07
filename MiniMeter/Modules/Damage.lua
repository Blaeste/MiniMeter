-- Modules/Damage.lua: damage done by each member of the group


local _, ns = ...


local names = ns.names


local Damage = ns.NewModule("damage")
Damage.perSecond = true		-- the window also shows damage per second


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
