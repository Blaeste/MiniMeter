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


-- Locks the window in place, or unlocks it
function commands.lock()
	ns.SetLocked(not ns.db.locked)
	print("|cff33ff99" .. addonName .. "|r: window " .. (ns.db.locked and "locked" or "unlocked"))
end


-- Hides the window out of combat, or keeps it always shown
function commands.autohide()
	ns.SetAutoHide(not ns.db.autoHide)
	print("|cff33ff99" .. addonName .. "|r: auto-hide out of combat " .. (ns.db.autoHide and "on" or "off"))
end


-- Opens MiniMeter's page in the game's options
function commands.options()
	ns.OpenOptions()
end


-- The dark glow around the text: "/mm glow 3" sets a level, "/mm glow" goes to the next one
function commands.glow(arg)
	local level = tonumber(arg)
	if level then
		level = math.max(0, math.min(ns.GLOW_MAX, math.floor(level)))
	else
		level = ((ns.db.glow or ns.GLOW_DEFAULT) + 1) % (ns.GLOW_MAX + 1)
	end
	ns.db.glow = level
	ns.SetGlow(level)
	print("|cff33ff99" .. addonName .. "|r: text glow " .. level .. "/" .. ns.GLOW_MAX)
end


-- The size of the whole window, texts included: "/mm scale 130" sets 130%,
-- "/mm scale" alone tells the current size
function commands.scale(arg)
	local percent = tonumber((arg:gsub("%%", "")))
	if percent then
		percent = ns.SetScale(percent)
	else
		percent = ns.db.scale
	end
	print("|cff33ff99" .. addonName .. "|r: window size " .. percent .. "% (/mm scale " .. ns.SCALE_MIN .. " to " .. ns.SCALE_MAX .. ", or Ctrl + mouse wheel over the window)")
end


function commands.help()
	print("|cff33ff99" .. addonName .. "|r commands:")
	print("  /mm - show or hide the window")
	print("  /mm show, hide, reset, help")
	print("  /mm minimap - show or hide the minimap button")
	print("  /mm options - the options page (lock, auto-hide, minimap button)")
	print("  /mm lock - lock or unlock the window: no move, no resize with the mouse")
	print("  /mm autohide - hide the window out of combat, or always show it")
	print("  /mm glow 0-" .. ns.GLOW_MAX .. " - the dark glow around the text (" .. ns.GLOW_DEFAULT .. " by default); /mm glow alone: the next level")
	print("  /mm scale " .. ns.SCALE_MIN .. "-" .. ns.SCALE_MAX .. " - the size of the whole window, texts included (" .. ns.SCALE_DEFAULT .. " by default); or Ctrl + mouse wheel over the window")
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
	local word, arg = text:lower():match("^%s*(%S+)%s*(%S*)")	-- the first word, nil if there is none, and the next one
	if not word then
		ns.Toggle()
	elseif commands[word] then
		commands[word](arg)
	elseif not ns.SetMode(word) then
		commands.help()
	end
end
