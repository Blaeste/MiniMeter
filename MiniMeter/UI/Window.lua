-- UI/Window.lua: a window that shows one module as bars

local _, ns = ...

local min = math.min
local GetCombatSessionFromType = C_DamageMeter.GetCombatSessionFromType
local CLASS_COLORS = RAID_CLASS_COLORS


local WIDTH = 220				-- window width, in pixels
local BAR_HEIGHT = 18			-- height of one bar, gap included
local MAX_BARS = 8				-- bars shown at most
local TITLE_HEIGHT = 20			-- room for the title above the bars
local REFRESH = 0.25			-- seconds between two refreshes (4 per second)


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
title:SetText("MiniMeter - Damage")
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
local function Refresh()
	if not ns.dirty then return end		-- the game's meter has not changed
	ns.dirty = false

	local session = GetCombatSessionFromType(ns.SESSION_CURRENT, ns.meterType)
	if not session then return end

	-- The sources come sorted by the game, highest first.
	-- In combat, the amounts and names are secret: we pass them to the
	-- widgets as they are, wihout any calculation or comparison.
	local sources = session.combatSources
	local shown = min(#sources, MAX_BARS)

	for i = 1, shown do
		local source = sources[i]
		local bar = GetBar(i)
		bar:SetMinMaxValues(0, session.maxAmount or 0)	-- the highest fills the bar
		bar:SetValue(source.totalAmount)
		bar.left:SetFormattedText("%d. %s", i, source.name)
		bar.right:SetFormattedText("%d (%.1f)", source.totalAmount, source.amountPerSecond)

		-- The class is never sercret: color the bar with it
		local color = CLASS_COLORS[source.classFilename]
		if color then
			bar:SetStatusBarColor(color.r, color.g, color.b)
		else
			bar:SetStatusBarColor(0.5, 0.5, 0.5)	-- not class (pet, creature..)
		end
		bar:Show()
	end

	for i = shown + 1, #bars do		-- hide the bars ze don't need
		bars[i]:Hide()
	end
end

C_Timer.NewTicker(REFRESH, Refresh)
