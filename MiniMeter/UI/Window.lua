-- UI/Window.lua: a window that shows the game's meter as bars

local _, ns = ...

local min = math.min
local GetCombatSessionFromType = C_DamageMeter.GetCombatSessionFromType
local GetCombatSessionFromID = C_DamageMeter.GetCombatSessionFromID
local GetAvailableCombatSessions = C_DamageMeter.GetAvailableCombatSessions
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

-- Drag it with the left mouse button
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
title:SetPoint("LEFT", window, "TOPLEFT", 6, -TITLE_HEIGHT / 2)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)	-- too long: cut with "..."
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
-- The fight shown
----------------------------------------------------------------

-- Position of the fight shown in the game's list of fights, nil if it's not there
local function ViewPosition(list)
	for i = 1, #list do
		if list[i].sessionID == ns.view then return i end
	end
end


-- Reads the fight to show and writes its name in the title:
-- the past fight ns.view if the game still keeps it, else the current fight
local function ReadSession()
	if ns.view then
		local list = GetAvailableCombatSessions()
		local pos = ViewPosition(list)
		if pos then
			title:SetFormattedText("%s (%d/%d)", list[pos].name, pos, #list)
			return GetCombatSessionFromID(ns.view, ns.meterType)
		end
		ns.view = nil 	-- the game no longer keeps that fight
	end
	title:SetText("Current fight")
	return GetCombatSessionFromType(ns.SESSION_CURRENT, ns.meterType)
end


----------------------------------------------------------------
-- Refresh
----------------------------------------------------------------
local function Refresh()
	if not ns.dirty then return end		-- the game's meter has not changed
	ns.dirty = false

	local session = ReadSession()
	if not session then return end

	-- The sources come sorted by the game, highest first.
	-- In combat, the amounts and names are secret: we pass them to the
	-- widgets as they are, without any calculation or comparison.
	local sources = session.combatSources
	local shown = min(#sources, MAX_BARS)

	for i = 1, shown do
		local source = sources[i]
		local bar = GetBar(i)
		bar:SetMinMaxValues(0, session.maxAmount or 0)	-- the highest fills the bar
		bar:SetValue(source.totalAmount)
		bar.left:SetFormattedText("%d. %s", i, source.name)
		bar.right:SetFormattedText("%d (%.1f)", source.totalAmount, source.amountPerSecond)

		-- The class is never secret: color the bar with it
		local color = CLASS_COLORS[source.classFilename]
		if color then
			bar:SetStatusBarColor(color.r, color.g, color.b)
		else
			bar:SetStatusBarColor(0.5, 0.5, 0.5)	-- no class (a pet, a creature)
		end
		bar:Show()
	end

	for i = shown + 1, #bars do		-- hide the bars we don't need
		bars[i]:Hide()
	end
end


----------------------------------------------------------------
-- Navigation and reset buttons, in the title bar
----------------------------------------------------------------

-- Moves through the fights: -1 = the one before, +1 = the one after.
-- Positions 1 to #list are the fights the game keeps, #list + 1 is the current one.
local function Step(delta)
	local list = GetAvailableCombatSessions()
	local current = #list + 1
	local pos = (ViewPosition(list) or current) + delta
	if pos < 1 or pos > current then return end		-- already at the end
	if pos == current then
		ns.view = nil
	else
		ns.view = list[pos].sessionID
	end
	ns.dirty = true
end


-- A small text button
local function NewButton(text, width, onClick)
	local button = CreateFrame("Button", nil, window)
	button:SetSize(width, 16)
	button:SetNormalFontObject("GameFontNormalSmall")			-- yellow text
	button:SetHighlightFontObject("GameFontHighlightSmall")		-- white when the mouse is over it
	button:SetText(text)
	button:SetScript("OnClick", onClick)
	return button
end


-- Empties the game's meter: it answers with DAMAGE_METER_RESET
local resetButton = NewButton("Reset", 34, function() C_DamageMeter.ResetAllCombatSessions() end)
resetButton:SetPoint("RIGHT", window, "TOPRIGHT", -4, -TITLE_HEIGHT / 2)
window.resetButton = resetButton

local nextButton = NewButton(">", 16, function() Step(1) end)
nextButton:SetPoint("RIGHT", resetButton, "LEFT", -2, 0)
window.nextButton = nextButton

local prevButton = NewButton("<", 16, function() Step(-1) end)
prevButton:SetPoint("RIGHT", nextButton, "LEFT", -2, 0)
window.prevButton = prevButton


-- The title stops before the arrows: a long name is cut
title:SetPoint("RIGHT", prevButton, "LEFT", -4, 0)

C_Timer.NewTicker(REFRESH, Refresh)
