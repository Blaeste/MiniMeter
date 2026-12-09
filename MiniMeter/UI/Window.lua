-- UI/Window.lua: a window that shows the game's meter as bars

local _, ns = ...

local min = math.min
local GetCombatSessionFromType = C_DamageMeter.GetCombatSessionFromType
local GetCombatSessionFromID = C_DamageMeter.GetCombatSessionFromID
local GetAvailableCombatSessions = C_DamageMeter.GetAvailableCombatSessions
local GetCombatSessionSourceFromType = C_DamageMeter.GetCombatSessionSourceFromType
local GetCombatSessionSourceFromID = C_DamageMeter.GetCombatSessionSourceFromID
local GetSpellName = C_Spell.GetSpellName
local issecretvalue = issecretvalue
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
window:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	-- Remember where it is: its point, the point of the screen it's attached to, and the gap
	local point, _, relativePoint, x, y = self:GetPoint()
	ns.db.point, ns.db.relativePoint, ns.db.x, ns.db.y = point, relativePoint, x, y
end)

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


-- Finds the fight to show, and writes it in the title after head (the mode, or a player).
-- Returns how the game's meter finds that fight: true and its sessionID for a past
-- fight, false and a session type for the current fight or the overall total.
local function FindFight(head)
	if ns.view == ns.OVERALL then
		title:SetFormattedText("%s: Overall", head)
		return false, ns.SESSION_OVERALL
	end
	if ns.view then
		local list = GetAvailableCombatSessions()
		local pos = ViewPosition(list)
		if pos then
			title:SetFormattedText("%s: %s (%d/%d)", head, list[pos].name, pos, #list)
			return true, ns.view
		end
		ns.view = nil	-- the game no longer keeps that fight
	end
	title:SetFormattedText("%s: Current", head)
	return false, ns.SESSION_CURRENT
end


-- Reads what the window shows: the players of the fight, or the spells of the
-- player ns.sourceGUID. Returns that list, highest first, and the highest amount.
local function ReadEntries()
	if ns.sourceGUID then
		local byID, fight = FindFight(ns.sourceName)
		local Read = GetCombatSessionSourceFromType
		if byID then Read = GetCombatSessionSourceFromID end
		local data = Read(fight, ns.mode.type, ns.sourceGUID)
		if data then return data.combatSpells, data.maxAmount end
	else
		local byID, fight = FindFight(ns.mode.label)
		local Read = GetCombatSessionFromType
		if byID then Read = GetCombatSessionFromID end
		local data = Read(fight, ns.mode.type)
		if data then return data.combatSources, data.maxAmount end
	end
end


----------------------------------------------------------------
-- Refresh
----------------------------------------------------------------
local function Refresh()
	if not ns.dirty then return end		-- the game's meter has not changed
	if not window:IsShown() then return end	-- hidden: redraw when it's shown again
	ns.dirty = false

	local entries, maxAmount = ReadEntries()
	if not entries then return end

	-- The players, or the spells, come sorted by the game, highest first.
	-- In combat, the amounts and names are secret: we pass them to the
	-- widgets as they are, without any calculation or comparison.
	local shown = min(#entries, MAX_BARS)

	for i = 1, shown do
		local entry = entries[i]
		local bar = GetBar(i)
		bar:SetMinMaxValues(0, maxAmount or 0)	-- the highest fills the bar
		bar:SetValue(entry.totalAmount)
		if ns.mode.perSecond then
			bar.right:SetFormattedText("%d (%.1f)", entry.totalAmount, entry.amountPerSecond)
		else
			bar.right:SetFormattedText("%d", entry.totalAmount)
		end

		local class
		if ns.sourceGUID then
			-- A spell: its name comes from its ID, unless the game hides the ID
			if issecretvalue(entry.spellID) then
				bar.left:SetFormattedText("%d. ?", i)
			else
				bar.left:SetFormattedText("%d. %s", i, GetSpellName(entry.spellID) or "?")
			end
			class = ns.sourceClass
		else
			-- A player: the bar remembers who it is, for a right-click
			bar.left:SetFormattedText("%d. %s", i, entry.name)
			bar.sourceGUID = entry.sourceGUID
			bar.sourceName = entry.name
			bar.sourceClass = entry.classFilename
			class = entry.classFilename
		end

		-- The class is never secret: color the bar with it
		local color = CLASS_COLORS[class]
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
-- Positions 1 to #list are the fights the game keeps, #list + 1 is the current one,
-- #list + 2 the overall total.
local function Step(delta)
	local list = GetAvailableCombatSessions()
	local current = #list + 1
	local overall = #list + 2
	local pos = ViewPosition(list) or current
	if ns.view == ns.OVERALL then
		pos = overall
	end
	pos = pos + delta
	if pos < 1 or pos > overall then return end		-- already at the end
	if pos == overall then
		ns.SetView(ns.OVERALL)
	elseif pos == current then
		ns.SetView(nil)
	else
		ns.SetView(list[pos].sessionID)
	end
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


-- The mouse wheel over the window browses the fights too: up = older, down = newer
window:EnableMouseWheel(true)
window:SetScript("OnMouseWheel", function(self, delta)
	Step(-delta)	-- delta = 1 when the wheel turns up, -1 when it turns down
end)


-- The title stops before the arrows: a long name is cut
title:SetPoint("RIGHT", prevButton, "LEFT", -4, 0)


----------------------------------------------------------------
-- Right-click: the spells of a player
----------------------------------------------------------------

-- On a player's bar, shows their spells. In the spells, back to the players.
window:SetScript("OnMouseUp", function(self, button)
	if button ~= "RightButton" then return end
	if ns.sourceGUID then
		ns.SetSource(nil)
		return
	end
	for i = 1, #bars do
		local bar = bars[i]
		-- In combat, the game hides who it is (a secret GUID): the spells wait for the end of the fight
		if bar:IsShown() and bar:IsMouseOver() and bar.sourceGUID and not issecretvalue(bar.sourceGUID) then
			ns.SetSource(bar.sourceGUID, bar.sourceName, bar.sourceClass)
			return
		end
	end
end)


----------------------------------------------------------------
-- Settings
----------------------------------------------------------------

-- Puts the window back where it was, shown or hidden (at login, once the settings are loaded)
function ns.RestoreWindow()
	local db = ns.db
	if db.point then
		window:ClearAllPoints()
		window:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
	end
	window:SetShown(db.shown)
end


-- Shows or hides the window, and remembers it
function ns.SetShown(shown)
	ns.db.shown = shown
	window:SetShown(shown)
end


C_Timer.NewTicker(REFRESH, Refresh)
