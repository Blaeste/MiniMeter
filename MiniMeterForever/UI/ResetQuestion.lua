-- UI/ResetQuestion.lua: "Reset the meter?", asked in a new instance
-- It's our own small window, not one of the game's popups (StaticPopup_Show): the game
-- shares those with its own windows, and then blames MiniMeter for actions it did itself
-- ("MiniMeterForever has been blocked from an action...").

local addonName, ns = ...


local question = CreateFrame("Frame", "MiniMeterResetQuestion", UIParent)
question:SetSize(300, 92)
question:SetPoint("TOP", 0, -160)
question:SetFrameStrata("DIALOG")
question:EnableMouse(true)		-- the clicks don't go through it
question:Hide()
ns.resetQuestion = question

-- The same dark background as the window, with a thin edge
local edge = question:CreateTexture(nil, "BACKGROUND")
edge:SetAllPoints()
edge:SetColorTexture(0.3, 0.3, 0.33, 1)
local background = question:CreateTexture(nil, "BORDER")
background:SetPoint("TOPLEFT", 1, -1)
background:SetPoint("BOTTOMRIGHT", -1, 1)
background:SetColorTexture(0.05, 0.05, 0.06, 1)

local text = question:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
text:SetPoint("TOPLEFT", 12, -14)
text:SetPoint("TOPRIGHT", -12, -14)
question.text = text


local function NewButton(label, onClick)
	local button = CreateFrame("Button", nil, question, "UIPanelButtonTemplate")
	button:SetSize(110, 22)
	button:SetText(label)
	button:SetScript("OnClick", function()
		question:Hide()
		if onClick then onClick() end
	end)
	return button
end

-- YES and NO: the game's words, in the language of the game
question.yes = NewButton(YES, function() C_DamageMeter.ResetAllCombatSessions() end)
question.yes:SetPoint("BOTTOMRIGHT", question, "BOTTOM", -4, 12)
question.no = NewButton(NO)
question.no:SetPoint("BOTTOMLEFT", question, "BOTTOM", 4, 12)


function ns.AskReset(instanceName)
	text:SetText("MiniMeter: you entered " .. instanceName .. ".\nReset the meter?")
	question:Show()
end

-- Returns true if the question was waiting for an answer
function ns.HideResetQuestion()
	local wasShown = question:IsShown()
	question:Hide()
	return wasShown
end
