-- UI/Window.lua: a window that shows the game's meter as bars

local _, ns = ...

local min = math.min
local GetCombatSessionFromType = C_DamageMeter.GetCombatSessionFromType
local GetCombatSessionFromID = C_DamageMeter.GetCombatSessionFromID
local GetAvailableCombatSessions = C_DamageMeter.GetAvailableCombatSessions
local GetCombatSessionSourceFromType = C_DamageMeter.GetCombatSessionSourceFromType
local GetCombatSessionSourceFromID = C_DamageMeter.GetCombatSessionSourceFromID
local GetSpellName = C_Spell.GetSpellName
local GetSpellTexture = C_Spell.GetSpellTexture
local issecretvalue = issecretvalue

local CLASS_COLORS = RAID_CLASS_COLORS
local CLASS_ICONS = CLASS_ICON_TCOORDS or {}

local WIDTH = 260				-- window width, in pixels
local BAR_HEIGHT = 18			-- height of one bar, gap included
local ICON_SIZE = BAR_HEIGHT - 1	-- the icon is a square as high as the bar
local MAX_BARS = 10				-- bars shown at most
local TITLE_HEIGHT = 20			-- room for the title above the bars
local PCT_WIDTH = 38			-- room for the % on the right of a bar
local BAR_ALPHA = 0.8			-- the bars let a bit of the background through
local CROP = 0.08				-- icons have a border: cut 8% on each side
local CLASS_ICON_FILE = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"
local REFRESH = 0.25			-- seconds between two refreshes (4 per second)


----------------------------------------------------------------
-- The font of every text of the window: change it here, everything follows
----------------------------------------------------------------
local font = CreateFont("MiniMeterFont")
font:SetTextColor(1, 1, 1)

-- The dark glow around the text, from 0 (none) to 4 (strongest).
-- OUTLINE draws a black edge all around each letter, like an outer glow;
-- the drop shadow under it adds depth. Each level: outline, shadow offset, shadow opacity.
local GLOWS = {
	[0] = { "",             0,   0   },	-- plain text
	[1] = { "",             1,   1   },	-- a drop shadow only
	[2] = { "OUTLINE",      1,   0.6 },	-- thin outline + soft shadow (default)
	[3] = { "OUTLINE",      1.5, 1   },	-- thin outline + strong shadow
	[4] = { "THICKOUTLINE", 1.5, 1   },	-- thick outline + strong shadow
}
ns.GLOW_MAX = #GLOWS
ns.GLOW_DEFAULT = 2

-- Sets the glow of every text of the window (they all use this font)
function ns.SetGlow(level)
	local glow = GLOWS[level] or GLOWS[ns.GLOW_DEFAULT]
	font:SetFont("Fonts\\ARIALN.TTF", 11, glow[1])
	font:SetShadowOffset(glow[2], -glow[2])
	font:SetShadowColor(0, 0, 0, glow[3])
	-- The letters changed width: the texts measure themselves again
	if ns.RelayoutTexts then ns.RelayoutTexts() end
end
ns.SetGlow(ns.GLOW_DEFAULT)	-- until the settings are loaded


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
window:SetScript("OnDragStart", function(self)
	if ns.db.locked then return end
	self:StartMoving()
end)
window:SetScript("OnDragStop", function(self)
	self:StopMovingOrSizing()
	-- Remember where it is: its point, the point of the screen it's attached to, and the gap
	local point, _, relativePoint, x, y = self:GetPoint()
	ns.db.point, ns.db.relativePoint, ns.db.x, ns.db.y = point, relativePoint, x, y
end)

-- Dark, half transparent background
local background = window:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0.03, 0.03, 0.04, 0.72)

-- The title bar: a darker strip at the top
local titleBar = window:CreateTexture(nil, "BORDER")
titleBar:SetPoint("TOPLEFT")
titleBar:SetPoint("TOPRIGHT")
titleBar:SetHeight(TITLE_HEIGHT)
titleBar:SetColorTexture(0.08, 0.08, 0.09, 1)


local title = window:CreateFontString(nil, "OVERLAY", "MiniMeterFont")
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

	-- Two points: the bar goes from the icon to the right edge of the window
	local top = -TITLE_HEIGHT - 1 - (i - 1) * BAR_HEIGHT
	bar = CreateFrame("StatusBar", nil, window)
	bar:SetPoint("TOPLEFT", ICON_SIZE, top)
	bar:SetPoint("TOPRIGHT", 0, top)
	bar:SetHeight(ICON_SIZE)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.5, 0.5, 0.5, BAR_ALPHA)	-- grey until it's colored: never white text on a white bar

	-- What the bar doesn't fill: a faint stripe
	local back = bar:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(1, 1, 1, 0.05)

	-- The icon, just left of the bar: it belongs to the bar, so it hides with it
	bar.icon = bar:CreateTexture(nil, "ARTWORK")
	bar.icon:SetSize(ICON_SIZE, ICON_SIZE)
	bar.icon:SetPoint("RIGHT", bar, "LEFT")

	-- Never on two lines: one line per bar, whatever the glow
	bar.pct = bar:CreateFontString(nil, "OVERLAY", "MiniMeterFont")
	bar.pct:SetPoint("RIGHT", -4, 0)
	bar.pct:SetWordWrap(false)
	bar.right = bar:CreateFontString(nil, "OVERLAY", "MiniMeterFont")
	bar.right:SetPoint("RIGHT", -4, 0)
	bar.right:SetWordWrap(false)
	bar.left = bar:CreateFontString(nil, "OVERLAY", "MiniMeterFont")
	bar.left:SetPoint("LEFT", 4, 0)
	bar.left:SetPoint("RIGHT", bar.right, "LEFT", -4, 0)
	bar.left:SetJustifyH("LEFT")
	bar.left:SetWordWrap(false)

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


-- A value the game may hide in combat: the value, or nil when it's a secret.
-- Comparing a secret, or using it as a table key, raises a Lua error.
local function Readable(value)
	if issecretvalue(value) then return nil end
	return value
end


-- The class of a player of the fight, nil when the game hides it.
-- Our own class is always known: in combat our bar keeps its color.
local function ClassOf(entry)
	local class = Readable(entry.classFilename)
	if not class and Readable(entry.isLocalPlayer) then
		local _, playerClass = UnitClass("player")
		class = playerClass
	end
	return class
end


-- The icon of a player: their spec, or else their class, or else a grey square.
-- specIconID and class must be readable: nil when the game hides them (see Readable)
local function SetPlayerIcon(icon, specIconID, class)
	local coords = CLASS_ICONS[class]
	if specIconID and specIconID ~= 0 then
		icon:SetTexture(specIconID)
		icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	elseif coords then
		icon:SetTexture(CLASS_ICON_FILE)
		icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
	else
		icon:SetColorTexture(0.3, 0.3, 0.3)
	end
end


-- The total of every entry, to compute each one's share. Returns nil in combat.
local function SumAmounts(entries)
	local total = 0
	for i = 1, #entries do
		local amount = entries[i].totalAmount
		if issecretvalue(amount) then return nil end
		total = total + amount
	end
	if total > 0 then return total end
end


-- A total with thousands separators (1,234,567, or 1 234 567 on a French client).
-- Returns nil when the game hides the amount (a secret, in combat) and the game's
-- BreakUpLargeNumbers refuses it: the caller then writes plain digits.
local floor = math.floor
local BreakUpLargeNumbers = BreakUpLargeNumbers
local function Separated(amount)
	if not issecretvalue(amount) then
		return BreakUpLargeNumbers(floor(amount + 0.5))
	end
	local ok, text = pcall(BreakUpLargeNumbers, amount)
	if ok then return text end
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
	local total = SumAmounts(entries)

	for i = 1, shown do
		local entry = entries[i]
		local bar = GetBar(i)
		bar:SetMinMaxValues(0, maxAmount or 0)	-- the highest fills the bar
		bar:SetValue(entry.totalAmount)
		local amount = Separated(entry.totalAmount)
		if ns.mode.perSecond then
			if amount then
				bar.right:SetFormattedText("%s (%.1f)", amount, entry.amountPerSecond)
			else
				bar.right:SetFormattedText("%d (%.1f)", entry.totalAmount, entry.amountPerSecond)
			end
		elseif amount then
			bar.right:SetText(amount)
		else
			bar.right:SetFormattedText("%d", entry.totalAmount)
		end

		-- The share of the total: out of combat only
		if total then
			bar.pct:SetFormattedText("%.1f%%", entry.totalAmount / total * 100)
			bar.right:SetPoint("RIGHT", -PCT_WIDTH, 0)
		else
			bar.pct:SetText("")
			bar.right:SetPoint("RIGHT", -4, 0)
		end

		local class
		if ns.sourceGUID then
			-- A spell: its name comes from its ID, unless the game hides the ID
			if issecretvalue(entry.spellID) then
				bar.left:SetFormattedText("%d. ?", i)
				bar.icon:SetColorTexture(0.3, 0.3, 0.3)
			else
				bar.left:SetFormattedText("%d. %s", i, GetSpellName(entry.spellID) or "?")
				local icon = GetSpellTexture(entry.spellID)
				bar.icon:SetTexture(icon)
				bar.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
			end
			class = ns.sourceClass
		else
			-- A player: the bar remembers who it is, for a right-click.
			-- In combat the game may hide their class and spec (secrets): grey, then
			class = ClassOf(entry)
			bar.left:SetFormattedText("%d. %s", i, entry.name)
			bar.sourceGUID = entry.sourceGUID
			bar.sourceName = entry.name
			bar.sourceClass = class
			SetPlayerIcon(bar.icon, Readable(entry.specIconID), class)
		end

		-- Color the bar with the class, when the game doesn't hide it
		local color = class and CLASS_COLORS[class]
		if color then
			bar:SetStatusBarColor(color.r, color.g, color.b, BAR_ALPHA)
		else
			bar:SetStatusBarColor(0.5, 0.5, 0.5, BAR_ALPHA)	-- no class (a pet, a creature)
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


local buttons = {}		-- every button of the title bar, to resize them when the glow changes

-- Fits a button to its text: never narrower than its minimum width,
-- wider when a thick glow makes the letters wider (else the text breaks on two lines)
local function FitButton(button)
	local text = button:GetFontString()
	text:SetText("")				-- forget the width measured with the old glow
	text:SetText(button.label)
	button:SetWidth(math.max(button.minWidth, math.ceil(text:GetStringWidth()) + 6))
end


-- A small flat button: a dark square with a text
local function NewButton(text, width, onClick)
	local button = CreateFrame("Button", nil, window)
	button:SetSize(width, 14)
	button.label, button.minWidth = text, width
	buttons[#buttons + 1] = button

	local back = button:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.14, 0.14, 0.16, 1)

	-- The HIGHLIGHT layer of a button (over)
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.15)

	button:SetNormalFontObject(font)
	button:SetText(text)
	button:GetFontString():SetWordWrap(false)
	button:SetScript("OnClick", onClick)
	return button
end


-- After a glow or size change: the buttons fit their text again, and the bars and
-- the title are rewritten at once, measured with the new letters
function ns.RelayoutTexts()
	for i = 1, #buttons do
		FitButton(buttons[i])
	end
	for i = 1, #bars do
		local bar = bars[i]
		bar.left:SetText("")
		bar.right:SetText("")
		bar.pct:SetText("")
	end
	title:SetText("")
	ns.dirty = true
	Refresh()		-- now: waiting for the ticker would leave the texts empty for a moment
end


-- Empties the game's meter: it answers with DAMAGE_METER_RESET
local resetButton = NewButton("Reset", 32, function() C_DamageMeter.ResetAllCombatSessions() end)
resetButton:SetPoint("RIGHT", window, "TOPRIGHT", -3, -TITLE_HEIGHT / 2)
window.resetButton = resetButton

local nextButton = NewButton(">", 16, function() Step(1) end)
nextButton:SetPoint("RIGHT", resetButton, "LEFT", -2, 0)
window.nextButton = nextButton

local prevButton = NewButton("<", 16, function() Step(-1) end)
prevButton:SetPoint("RIGHT", nextButton, "LEFT", -2, 0)
window.prevButton = prevButton

-- Left of the arrows: cycles through the modes (Damage, Healing, Absorbs...).
-- Hover: the tooltip names the mode a click goes to.
local function ShowModeTooltip(self)
	local after
	for i = 1, #ns.MODES do
		if ns.MODES[i] == ns.mode then after = ns.MODES[i + 1] or ns.MODES[1] end
	end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine("Showing: " .. ns.mode.label, 1, 0.82, 0)
	if after then GameTooltip:AddLine("Click: " .. after.label, 1, 1, 1) end
	GameTooltip:Show()
end

local modeButton = NewButton("Mode", 30, function(self)
	ns.NextMode()
	ShowModeTooltip(self)		-- the tooltip follows the new mode
end)
modeButton:SetPoint("RIGHT", prevButton, "LEFT", -2, 0)
modeButton:SetScript("OnEnter", ShowModeTooltip)
modeButton:SetScript("OnLeave", GameTooltip_Hide)
window.modeButton = modeButton


-- The size of the whole window, in %: bars, icons, buttons and texts together
ns.SCALE_MIN, ns.SCALE_MAX, ns.SCALE_DEFAULT = 50, 250, 100
local SCALE_STEP = 5			-- one notch of Ctrl + mouse wheel

-- Sets the size, remembers it, and returns the size really set (kept within the limits)
function ns.SetScale(percent)
	percent = math.max(ns.SCALE_MIN, min(ns.SCALE_MAX, math.floor(percent + 0.5)))
	-- The gap to the screen is counted in the window's own scale:
	-- convert it, or the window would move when its size changes
	local ratio = window:GetScale() / (percent / 100)
	local point, _, relativePoint, x, y = window:GetPoint()
	x, y = x * ratio, y * ratio
	window:SetScale(percent / 100)
	window:ClearAllPoints()
	window:SetPoint(point, UIParent, relativePoint, x, y)

	local db = ns.db
	db.scale = percent
	db.point, db.relativePoint, db.x, db.y = point, relativePoint, x, y
	ns.RelayoutTexts()		-- the letters are drawn at another size: measure them again
	return percent
end


-- The mouse wheel over the window browses the fights too: up = older, down = newer.
-- With Ctrl held, it changes the size of the window: up = bigger, down = smaller
window:EnableMouseWheel(true)
window:SetScript("OnMouseWheel", function(self, delta)
	if IsControlKeyDown() then
		if ns.db.locked then return end		-- locked: neither moved nor resized with the mouse
		ns.SetScale(ns.db.scale + delta * SCALE_STEP)
		return
	end
	Step(-delta)	-- delta = 1 when the wheel turns up, -1 when it turns down
end)


-- The title stops before the Mode button: a long name is cut
title:SetPoint("RIGHT", modeButton, "LEFT", -4, 0)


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
-- Auto-hide: the window shows up when a fight starts, and hides a moment after it ends
----------------------------------------------------------------
local HIDE_DELAY = 10		-- seconds it stays after the fight, or after the mouse leaves it

local hideAt = 0			-- GetTime() when it hides
local dismissed = false		-- the player hid it during this fight: it stays hidden until the next one

-- The game moved this function: the old name no longer exists on the recent clients
local IsBossFight = C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress or IsEncounterInProgress

-- Is someone of the group in combat?
local function GroupInCombat()
	local prefix = IsInRaid() and "raid" or "party"
	for i = 1, GetNumGroupMembers() do
		local fighting = UnitAffectingCombat(prefix .. i)	-- (false for a unit that doesn't exist)
		if not issecretvalue(fighting) and fighting then return true end
	end
	return false
end

-- A dead player leaves combat while the group still fights: the fight goes on
local function InFight()
	if InCombatLockdown() then return true end
	if IsBossFight and IsBossFight() then return true end
	return UnitIsDeadOrGhost("player") and GroupInCombat()
end

local function KeepShown()
	hideAt = GetTime() + HIDE_DELAY
end

-- Four times per second. Does nothing unless the option is on.
local function UpdateAutoHide()
	local db = ns.db
	if not (db and db.shown and db.autoHide) then return end
	if InFight() then
		if dismissed then return end
		KeepShown()
		window:Show()
		return
	end
	dismissed = false
	if not window:IsShown() then return end		-- (IsMouseOver is true over a hidden window too)
	if window:IsMouseOver() then
		KeepShown()
	elseif GetTime() >= hideAt then
		window:Hide()
	end
end


----------------------------------------------------------------
-- Settings
----------------------------------------------------------------

-- Puts the window back where it was, shown or hidden (at login, once the settings are loaded)
function ns.RestoreWindow()
	local db = ns.db
	window:Hide()		-- nothing is drawn, and the game's meter not read, until everything is in place
	window:SetScale(db.scale / 100)		-- before the position, saved in this scale
	ns.SetGlow(db.glow)
	if db.point then
		window:ClearAllPoints()
		window:SetPoint(db.point, UIParent, db.relativePoint, db.x, db.y)
	end
	window:SetShown(db.shown and (not db.autoHide or InFight()))
end


-- Shows or hides the window, and remembers it
function ns.SetShown(shown)
	ns.db.shown = shown
	dismissed = false
	KeepShown()
	window:SetShown(shown)
end


-- A click on the minimap button, or /mm alone. With auto-hide, it only shows or
-- hides the window for now: the next fight shows it again.
function ns.Toggle()
	if not (ns.db.shown and ns.db.autoHide) then
		ns.SetShown(not ns.db.shown)
	elseif window:IsShown() then
		dismissed = InFight()
		window:Hide()
	else
		dismissed = false
		KeepShown()
		window:Show()
	end
end


-- Locked: the mouse can't move nor resize the window. Its buttons still work.
function ns.SetLocked(locked)
	ns.db.locked = locked
	if locked then window:StopMovingOrSizing() end
end


-- Turned on, the window stays a moment before it hides; turned off, it's back at once
function ns.SetAutoHide(on)
	ns.db.autoHide = on
	if ns.db.shown then
		dismissed = false
		KeepShown()
		window:Show()
	end
end


C_Timer.NewTicker(REFRESH, function()
	UpdateAutoHide()
	Refresh()
end)
