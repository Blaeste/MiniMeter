-- Commands.lua: the /mm slash command

local addonName, ns = ...


local commands = {}		-- commands.word = function to call for "/mm word"


function commands.show()
	ns.SetShown(true)
end


function commands.hide()
	ns.SetShown(false)
end


function commands.reset()
	C_DamageMeter.ResetAllCombatSessions()
end


function commands.current()
	ns.SetView(nil)
end


function commands.overall()
	ns.SetView(ns.OVERALL)
end


-- Shows or hides the button on the minimap
function commands.minimap()
	ns.SetMinimapShown(not ns.db.minimap)
end


function commands.help()
	print("|cff33ff99" .. addonName .. "|r commands:")
	print("  /mm - show or hide the window")
	print("  /mm show, hide, reset, help")
	print("  /mm minimap - show or hide the minimap button")
	print("  /mm current, overall - the current fight, or everything since the last reset")
	print("  Right-click a player's bar: their spells. Right-click again: back to the players")
	local keys = {}
	for i = 1, #ns.MODES do
		keys[i] = ns.MODES[i].key
	end
	print("  /mm " .. table.concat(keys, ", ") .. " - what the window shows")
end


-- The game calls SlashCmdList.MINIMETER for /mm and /minimeter,
-- with the text typed after the command
SLASH_MINIMETER1 = "/mm"
SLASH_MINIMETER2 = "/minimeter"

SlashCmdList.MINIMETER = function(text)
	local word = text:lower():match("%S+")		-- the first word, nil if there is none
	if not word then
		ns.SetShown(not ns.db.shown)
	elseif commands[word] then
		commands[word]()
	elseif not ns.SetMode(word) then
		commands.help()
	end
end
