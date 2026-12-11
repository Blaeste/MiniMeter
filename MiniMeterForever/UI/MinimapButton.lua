-- UI/MinimapButton.lua: a round button on the edge of the minimap, with MiniMeter's logo

local addonName, ns = ...

local LOGO = "Interface\\AddOns\\MiniMeterForever\\Logo"	-- Logo.tga, 64 x 64 (the game adds .tga itself)
local DEFAULT_ANGLE = 200		-- where the button sits the first time, in degrees (0 = right, 90 = top)


----------------------------------------------------------------
-- Where the button goes: on a circle around the minimap
----------------------------------------------------------------

local function PlaceButton(button)
	local angle = math.rad(ns.db.minimapAngle or DEFAULT_ANGLE)
	local radius = Minimap:GetWidth() / 2 + 10		-- just outside the edge of the map
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end


----------------------------------------------------------------
-- The button
----------------------------------------------------------------

-- The name lets minimap button collectors (MiniDock...) find it
local button = CreateFrame("Button", "MiniMeterMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
button:Hide()		-- shown at login, once the settings are loaded

-- The logo, round, inside the golden border of the game's minimap buttons
local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetTexture(LOGO)
icon:SetSize(20, 20)
icon:SetPoint("TOPLEFT", 6, -6)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")


-- The mode after the current one, back to the first after the last
local function NextMode()
	for i = 1, #ns.MODES do
		if ns.MODES[i] == ns.mode then
			local after = ns.MODES[i + 1] or ns.MODES[1]
			ns.SetMode(after.key)
			return
		end
	end
end


-- Left-click: show or hide the window. Right-click: the next mode (Damage, Healing...)
button:SetScript("OnClick", function(self, mouseButton)
	if mouseButton == "RightButton" then
		NextMode()
	else
		ns.SetShown(not ns.db.shown)
	end
	if GameTooltip:IsOwned(self) then
		self:GetScript("OnEnter")(self)		-- the tooltip shows the new mode
	end
end)


-- Drag: the button follows the mouse around the minimap
button:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", function()
		local mapX, mapY = Minimap:GetCenter()
		local mouseX, mouseY = GetCursorPosition()
		local scale = Minimap:GetEffectiveScale()	-- the mouse is in screen pixels, the map in its own scale
		mouseX, mouseY = mouseX / scale, mouseY / scale
		ns.db.minimapAngle = math.deg(math.atan2(mouseY - mapY, mouseX - mapX))
		PlaceButton(self)
	end)
end)

button:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
end)


button:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("|T" .. LOGO .. ":16|t " .. addonName)
	GameTooltip:AddLine("Showing: " .. ns.mode.label, 1, 0.82, 0)
	GameTooltip:AddLine("Left-click: show or hide the window", 1, 1, 1)
	GameTooltip:AddLine("Right-click: next mode", 1, 1, 1)
	GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
	GameTooltip:Show()
end)

button:SetScript("OnLeave", function()
	GameTooltip:Hide()
end)


----------------------------------------------------------------
-- Settings
----------------------------------------------------------------

-- Shows or hides the button, and remembers it (/mm minimap)
function ns.SetMinimapShown(shown)
	ns.db.minimap = shown
	if shown then
		PlaceButton(button)
	end
	button:SetShown(shown)
end


-- At login, after Core.lua has loaded the settings (this file is loaded after it,
-- so our PLAYER_LOGIN comes after its one)
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
	ns.SetMinimapShown(ns.db.minimap ~= false)	-- shown unless the player hid it
end)


-- The game's addon compartment (the list of addons under the minimap) calls this,
-- named in MiniMeter.toc: a click shows or hides the window
function MiniMeter_OnCompartmentClick()
	ns.SetShown(not ns.db.shown)
end
