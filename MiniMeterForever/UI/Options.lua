-- UI/Options.lua: MiniMeter's page in the game's options (Esc > Options > AddOns)

local addonName, ns = ...


local page = CreateFrame("Frame")
page.name = "MiniMeter Forever"
page:Hide()		-- the game shows it when its category is chosen
ns.optionsPage = page

local title = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("MiniMeter Forever")


-- The checkboxes: what they say, how to read the setting, how to change it
local OPTIONS = {
	{
		label = "Lock the window",
		help = "The mouse can't move nor resize it. Its buttons still work.",
		Get = function() return ns.db.locked end,
		Set = function(on) ns.SetLocked(on) end,
	},
	{
		label = "Hide out of combat",
		help = "The window shows up when a fight starts, and hides 10 seconds after it ends. It stays while the mouse is over it.",
		Get = function() return ns.db.autoHide end,
		Set = function(on) ns.SetAutoHide(on) end,
	},
	{
		label = "Minimap button",
		help = "Left-click: show or hide the window. Right-click: next mode.",
		Get = function() return ns.db.minimap end,
		Set = function(on) ns.SetMinimapShown(on) end,
	},
}

local checks = {}
page.checks = checks

for i = 1, #OPTIONS do
	local option = OPTIONS[i]
	local check = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	check:SetSize(26, 26)
	check:SetPoint("TOPLEFT", 14, -48 - (i - 1) * 50)
	check:SetScript("OnClick", function(self)
		option.Set(self:GetChecked() and true or false)
	end)

	local label = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	label:SetPoint("LEFT", check, "RIGHT", 4, 0)
	label:SetText(option.label)

	local help = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	help:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 30, 2)
	help:SetTextColor(0.6, 0.6, 0.6)
	help:SetText(option.help)

	checks[i] = check
end

local more = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
more:SetPoint("TOPLEFT", 18, -48 - #OPTIONS * 50 - 8)
more:SetText("Window size: Ctrl + mouse wheel over the window. All the commands: /mm help")

-- The settings may have changed since last time (/mm lock...): tick the boxes again
page:SetScript("OnShow", function()
	for i = 1, #OPTIONS do
		checks[i]:SetChecked(OPTIONS[i].Get())
	end
end)


local category = Settings.RegisterCanvasLayoutCategory(page, page.name)
Settings.RegisterAddOnCategory(category)

-- Opens the page. The game refuses to open its options in combat.
function ns.OpenOptions()
	if InCombatLockdown() then
		print("|cff33ff99" .. addonName .. "|r: the options open out of combat only")
		return
	end
	Settings.OpenToCategory(category:GetID())
end
