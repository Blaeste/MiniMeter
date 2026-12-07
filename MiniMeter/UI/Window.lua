-- UI/Window.lua: a window that shows one module as bars

local _, ns = ...

local format = string.format
local min = math.min
local sort = table.sort
local wipe = wipe

local WIDTH = 220				-- window width, in pixels
local BAR_HEIGHT = 18			-- height of one bar, gap included
local MAX_BARS = 8				-- bars shown at most
local TITLE_HEIGHT = 20			-- room for the title above the bars
local REFRESH = 0.25			-- seconds between two refreshes (4 per second)

local names = ns.names
local module = ns.modules[1]	-- the module shown (only dmg for now)


----------------------------------------------------------------
-- The window
----------------------------------------------------------------
local window = CreateFrame("Frame", "MiniMeterWindow", UIParent)
window:SetSize(WIDTH, TITLE_HEIGHT + MAX_BARS * BAR_HEIGHT)
window:SetPoint("CENTER")
window:SetClampedToScreen(true)

-- Drag it with left mouse button
window:SetMovable(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)

-- Dark, half transparent background
local background = window:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0, 0, 0, 0.6)

local title = window:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 6, -4)
title:SetText("MiniMeter")
window.title = title


----------------------------------------------------------------
-- The bars: created the first time they are needed, then reused
----------------------------------------------------------------
local bars = {}
window.bars = bars

local function GetBar(i)
	local bar = bars[i]
	if bar then return bar end

	bar = CreateFrame("StatusBar", nil, window)
	bar:SetSize(WIDTH - 4, BAR_HEIGHT - 2)
	bar:SetPoint("TOPLEFT", 2, -TITLE_HEIGHT - (i - 1) * BAR_HEIGHT)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetStatusBarColor(0.8, 0.3, 0.2)
	bar:SetMinMaxValues(0, 1)

	bar.left = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.left:SetPoint("LEFT", 4, 0)
	bar.right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.right:SetPoint("RIGHT", -4, 0)

	bars[i] = bar
	return bar
end


----------------------------------------------------------------
-- Refresh
----------------------------------------------------------------
local order = {}		-- GUIDs sorted by value, the same table at every refresh
local sortData			-- the values the comparison reads, set just before sorting

-- Comparison for table.sort: highest value first
local function ByValue(a, b)
	return sortData[a] > sortData[b]
end

local drawnSeg, drawnLast	-- the combat on screen, and its last event when drawn

local function Refresh()
	local seg = ns.current or ns.history[1]
	if not seg then return end
	if seg == drawnSeg and seg.last == drawnLast then return end -- nothing new
	drawnSeg, drawnLast = seg, seg.last

	-- Sort the actors by value, reusing the same table
	local data = seg[module.name]
	wipe(order)
	for guid in pairs(data) do
		order[#order + 1] = guid
	end
	sortData = data
	sort(order, ByValue)

	local duration = seg.last - seg.first
	local top = data[order[1]]		-- the highest value fills the whole bar
	local shown = min(#order, MAX_BARS)

	for i = 1, shown do
		local guid = order[i]
		local value = data[guid]
		local bar = GetBar(i)
		bar:SetValue(top > 0 and value / top or 0)
		bar.left:SetText(i .. ". " .. names[guid])
		if module.perSecond and duration > 0 then
			bar.right:SetText(format("%d (%.1f)", value, value / duration))
		else
			bar.right:SetText(format("%d", value))
		end
		bar:Show()
	end
	for i = shown + 1, #bars do		-- hide the bars we don't need
		bars[i]:Hide()
	end

	title:SetText(format("MiniMeter - Combat #%d (%d s)", seg.id, duration))
end

C_Timer.NewTicker(REFRESH, Refresh)
