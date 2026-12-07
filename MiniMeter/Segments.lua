-- Segments.lua: the combats (segments) and their history

local _, ns = ...


local format = string.format


local MAX_HISTORY = 5		-- number of finished combats we keep


local count = 0				-- number of segments started
ns.current = nil			-- the combat in progress (nil = no combat)
ns.history = {}				-- finished combats, newest first


-- Starts a segment and gives every module an empty table for its data
function ns.StartSegment(timestamp)
	count = count + 1
	local seg = { id = count, first = timestamp, last = timestamp }
	for i = 1, #ns.modules do
		seg[ns.modules[i].name] = {}
	end
	ns.current = seg
	return seg
end


-- Ends the current segment, puts it in the history and prints its report
function ns.EndSegment()
	local seg = ns.current
	if not seg then return end
	ns.current = nil

	table.insert(ns.history, 1, seg)
	if #ns.history > MAX_HISTORY then
		table.remove(ns.history)		-- drop the oldest
	end

	print(format("Combat #%d ended: %.1f s", seg.id, seg.last - seg.first))
	for i = 1, #ns.modules do
		local module = ns.modules[i]
		if module.Report then module.Report(seg) end
	end
end
