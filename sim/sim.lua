-- sim.lua: a fake WoW to run the addon outside the game
-- Usage (from ~/Desktop/Addon): lua sim/sim.lua

local ADDON = "MiniMeterForever"
local ns = {}   -- the private table WoW gives to the addon

----------------------------------------------------------------
-- Secret values: in combat, the game gives the addon numbers and names it
-- can display but not read. Here a secret is a table that raises an error
-- on arithmetic, comparison, indexing or call, like in game.
-- Differences with the game: type() says "table", and string.format()
-- refuses it (the widgets accept it, and that's what the addon uses).
----------------------------------------------------------------
local Secret = {}   -- metatable of every fake secret, and the key of its real value

local function Forbidden()
    error("attempt to use a secret value (arithmetic, comparison, index or call)", 2)
end

Secret.__add, Secret.__sub, Secret.__mul, Secret.__div = Forbidden, Forbidden, Forbidden, Forbidden
Secret.__mod, Secret.__pow, Secret.__unm = Forbidden, Forbidden, Forbidden
Secret.__lt, Secret.__le, Secret.__index, Secret.__call = Forbidden, Forbidden, Forbidden, Forbidden

local function MakeSecret(value)
    return setmetatable({ [Secret] = value }, Secret)
end

-- The real value behind a secret (in game, only the widgets can do that)
local function Reveal(value)
    if getmetatable(value) == Secret then return rawget(value, Secret) end
    return value
end

-- Reveal() on every value of a list
local function RevealAll(...)
    if select("#", ...) == 0 then return end
    return Reveal((...)), RevealAll(select(2, ...))
end

-- Concatenation is allowed: it gives a secret string
function Secret.__concat(a, b)
    return MakeSecret(Reveal(a) .. Reveal(b))
end

function issecretvalue(value)
    return getmetatable(value) == Secret
end

-- The first line of the addon in the call stack, "file:line: ". A function that
-- ends with "return F(...)" is no longer in the stack (tail call): then it's the
-- line that called that function.
local function AddonLine()
    for level = 2, 30 do
        local info = debug.getinfo(level, "Sl")
        if not info then break end
        if info.short_src:sub(1, #ADDON + 1) == ADDON .. "/" then
            return info.short_src .. ":" .. info.currentline .. ": "
        end
    end
    return ""
end

----------------------------------------------------------------
-- Fake WoW API (global on purpose: the addon looks it up in the globals)
----------------------------------------------------------------
function GetBuildInfo()
    return "1.60.1", "00000", "Dec 9 2026", 16001
end

function UnitName(unit) return "Tester" end
function UnitClass(unit) return "Mage", "MAGE", 8 end

-- A fake clock: TickTimers() moves it forward by 0.25 s
local now = 1000
function GetTime() return now end

-- Where the player is: the open world (type "none"), or an instance (EnterZone changes it)
local zone = { name = "Elwynn Forest", type = "none", id = 0 }
function GetInstanceInfo()
    -- name, instanceType, difficultyID, difficultyName, maxPlayers, dynamicDifficulty,
    -- isDynamic, instanceID, instanceGroupSize, lfgDungeonID
    return zone.name, zone.type, 0, "", 5, 0, false, zone.id, 0, nil
end

-- The mouse and the keyboard: the scenario changes them
local mouseX, mouseY = 0, 0
local ctrlDown = false
function GetCursorPosition() return mouseX, mouseY end
function IsControlKeyDown() return ctrlDown end
local shiftDown = false
function IsShiftKeyDown() return shiftDown end

-- Thousands separators, like an English client: 1234567 -> "1,234,567".
-- A secret number gives a secret text (warcraft.wiki.gg: "AllowedWhenTainted").
-- The scenario also plays a game that refuses it (breakUpSecrets = false),
-- because MiniMeter has a plan for that.
local breakUpSecrets = true
function BreakUpLargeNumbers(value)
    local secret = issecretvalue(value)
    if secret and not breakUpSecrets then
        error("bad argument #1 to 'BreakUpLargeNumbers' (secret value)", 2)
    end
    if type(Reveal(value)) ~= "number" then
        error("bad argument #1 to 'BreakUpLargeNumbers' (number expected, got " .. type(Reveal(value)) .. ")", 2)
    end
    local sign, digits = string.format("%d", Reveal(value)):match("^(-?)(%d+)$")
    local text = sign .. digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    if secret then return MakeSecret(text) end
    return text
end

-- The game's words for the popup buttons, in the language of the game
YES, NO = "Yes", "No"

-- The game's popups: an addon that uses them is blamed for the actions of the game's
-- own windows. MiniMeter has its own question instead.
StaticPopupDialogs = setmetatable({}, { __newindex = function()
    error("StaticPopupDialogs: don't use the game's popups", 2)
end })
function StaticPopup_Show()
    error("StaticPopup_Show: don't use the game's popups", 2)
end

-- Empties a table and keeps it (WoW's table.wipe)
function wipe(t)
    for key in pairs(t) do t[key] = nil end
    return t
end

RAID_CLASS_COLORS = {
    MAGE    = { r = 0.25, g = 0.78, b = 0.92 },
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    PRIEST  = { r = 1.00, g = 1.00, b = 1.00 },
}

-- Where each class is in the game's sheet of class icons (left, right, top, bottom)
CLASS_ICON_TCOORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 },
    MAGE    = { 0.25, 0.49609375, 0, 0.25 },
    PRIEST  = { 0.49609375, 0.7421875, 0.25, 0.5 },
}

-- A few spells, by spellID, and their icons
local SPELLS = { [133] = "Fireball", [116] = "Frostbolt", [6603] = "Auto Attack", [2061] = "Flash Heal", [2139] = "Counterspell" }
local SPELL_ICONS = { [133] = 9133, [116] = 9116, [6603] = 9603, [2061] = 9061, [2139] = 9139 }

-- The spec of each player, by the fileID of its icon (0 = none: the class icon shows)
local SPECS = { Tester = 9001, Healer = 9003 }

-- What sim/html.lua draws for each fake fileID: a square with a color and two letters
local TEXTURES = {
    [9001] = { "Fr", "#3f8fd8" },   -- Frost mage
    [9003] = { "Ho", "#e8e0b0" },   -- Holy priest
    [9133] = { "Fb", "#e8743b" },   -- Fireball
    [9116] = { "Fb", "#7fb8e8" },   -- Frostbolt
    [9603] = { "At", "#9a9a9a" },   -- Auto Attack
    [9061] = { "FH", "#f2e6a0" },   -- Flash Heal
    [9139] = { "Cs", "#a070e0" },   -- Counterspell
}

-- Who listens to what: listeners["PLAYER_LOGIN"] = { frame1, frame2, ... }
local listeners = {}

-- Like the game, a wrong argument is an error, at the addon's line
local function ArgError(n, fname, message)
    error(AddonLine() .. string.format("bad argument #%d to '%s' (%s)", n, fname, message), 0)
end

local function CheckNumber(value, n, fname)
    if type(value) ~= "number" then
        ArgError(n, fname, "number expected, got " .. type(value))
    end
end

-- A secret passed to the game's functions: the simulator refuses it. In game, the
-- documentation says these functions take secrets only from Blizzard's own code.
local function CheckNotSecret(value, n, fname)
    if issecretvalue(value) then
        ArgError(n, fname, "secret value: test it with issecretvalue first")
    end
end

-- Colors go from 0 to 1 in WoW, not from 0 to 255. The alpha is optional.
local function CheckColor(fname, r, g, b, a)
    local values = { r, g, b, a }
    for n = 1, 4 do
        local value = values[n]
        if n < 4 or value ~= nil then
            CheckNumber(value, n, fname)
            if value < 0 or value > 1 then
                ArgError(n, fname, "colors go from 0 to 1, got " .. value)
            end
        end
    end
end

-- Fake widgets (frames, textures, texts, fonts): they remember what the addon
-- sets, for the checks of the scenario and for the drawing of sim/html.lua
local Widget = {}   -- the methods every fake widget shares

local function noop() end

-- Real WoW methods that change nothing we check or draw: they do nothing here
local IGNORED = {
    "SetClampedToScreen", "SetOrientation", "SetMovable", "EnableMouse", "EnableMouseWheel",
    "RegisterForDrag", "StopMovingOrSizing", "SetHighlightFontObject",
    "SetFrameStrata", "SetFrameLevel", "RegisterForClicks", "SetHighlightTexture",
}
for i = 1, #IGNORED do
    Widget[IGNORED[i]] = noop
end

-- Any other name with a capital letter is a typo, or a method the simulator
-- does not know yet: stop at the addon's line that uses it
local WidgetMeta = {
    __index = function(self, key)
        local method = Widget[key]
        if method then return method end
        if key:match("^%u") then
            error("unknown widget method '" .. key .. "' (typo, or add it to the simulator)", 2)
        end
    end,
}

-- kind: "Frame", "StatusBar", "Button", "Texture", "FontString" or "Font"
local function NewWidget(kind, parent)
    return setmetatable({ kind = kind, parent = parent, scripts = {}, shown = true,
        points = {}, regions = {}, children = {} }, WidgetMeta)
end

local function IsWidget(value)
    return getmetatable(value) == WidgetMeta
end

-- The events the simulator sends. Like the game, registering another name is an
-- error (in game: only the names the game knows; add a new one here)
local EVENTS = {
    PLAYER_LOGIN = true, PLAYER_ENTERING_WORLD = true,
    PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true,
    DAMAGE_METER_COMBAT_SESSION_UPDATED = true, DAMAGE_METER_CURRENT_SESSION_UPDATED = true,
    DAMAGE_METER_RESET = true,
    CHAT_MSG_SYSTEM = true,
}

-- The game's message when an instance is reset
INSTANCE_RESET_SUCCESS = "%s has been reset."

function Widget:RegisterEvent(event)
    if not EVENTS[event] then
        error(AddonLine() .. "RegisterEvent: unknown event " .. tostring(event), 0)
    end
    listeners[event] = listeners[event] or {}
    table.insert(listeners[event], self)
end

-- Script names WoW knows: any other name is an error, like in game
local SCRIPTS = {
    OnEvent = true, OnUpdate = true, OnClick = true, OnEnter = true, OnLeave = true,
    OnDragStart = true, OnDragStop = true, OnMouseDown = true, OnMouseUp = true,
    OnShow = true, OnHide = true, OnMouseWheel = true,
}

function Widget:SetScript(name, fn)
    if not SCRIPTS[name] then
        error("unknown script '" .. tostring(name) .. "' (WoW script names look like OnClick)", 2)
    end
    self.scripts[name] = fn
end

-- The font of a text: its own, or the one of its font object
local function FontOf(widget)
    if widget.fontPath then return widget end
    return widget.fontObject
end

-- A text without a font can't be drawn: the game refuses it
local function CheckFont(widget, fname)
    if widget.kind == "FontString" and not (FontOf(widget) and FontOf(widget).fontPath) then
        error(AddonLine() .. fname .. "(): Font not set (give the FontString a font object, or call SetFont)", 0)
    end
end

-- Widgets accept secrets: they reveal them to display them.
-- The text of a button is in its font string, created by its first SetText
function Widget:SetText(text)
    if self.kind == "Button" then
        if not self.fontString then
            self.fontString = NewWidget("FontString", self)
            self.fontString.layer = "ARTWORK"
        end
        self.fontString.fontObject = self.fontObject
        self.fontString:SetText(text)
        return
    end
    CheckFont(self, "SetText")
    self.text = Reveal(text)
end
function Widget:GetFontString() return self.fontString end
function Widget:GetText()
    if self.kind == "Button" then return self.fontString and self.fontString.text end
    return self.text
end
function Widget:SetFormattedText(fmt, ...)
    CheckFont(self, "SetFormattedText")
    local ok, text = pcall(string.format, fmt, RevealAll(...))
    if not ok then
        -- A % sign alone: in a format, it is written %%
        local plain = type(fmt) == "string" and fmt:gsub("%%%%", "") or ""   -- without the %% signs
        if plain:find("%%[^%-%d%.cdiouxXeEfgGqs]") or plain:find("%%$") then
            text = text .. " (to show a % sign, write %% in the format)"
        end
        error(AddonLine() .. "SetFormattedText: " .. text, 0)
    end
    self.text = text
end
function Widget:SetMinMaxValues(min, max) self.min, self.max = Reveal(min), Reveal(max) end
function Widget:SetValue(value) self.value = Reveal(value) end
function Widget:Show() self.shown = true end
function Widget:Hide() self.shown = false end
function Widget:SetShown(shown) self.shown = shown and true or false end
function Widget:IsShown() return self.shown end
-- Shown, and every parent shown too
function Widget:IsVisible()
    if not self.shown then return false end
    if self.parent then return self.parent:IsVisible() end
    return true
end
-- Checkboxes
function Widget:SetChecked(checked) self.checked = checked and true or false end
function Widget:GetChecked() return self.checked == true end
function Widget:StartMoving() self.moves = (self.moves or 0) + 1 end
function Widget:IsMouseOver() return self.mouseOver == true end   -- set by the scenario

-- Position: each point is { point, relativeTo, relativePoint, x, y }
local POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

-- SetPoint(point [, relativeTo [, relativePoint]] [, x, y]), like the game.
-- Setting a point the widget already has moves it.
function Widget:SetPoint(point, ...)
    if not POINTS[point] then ArgError(1, "SetPoint", "unknown point " .. tostring(point)) end
    local relativeTo, relativePoint, x, y
    if type((...)) == "number" then
        x, y = ...
    else
        relativeTo, relativePoint, x, y = ...
        if type(relativePoint) == "number" then
            relativePoint, x, y = nil, relativePoint, x
        end
    end
    if type(relativeTo) == "string" then relativeTo = _G[relativeTo] end
    if relativeTo ~= nil and not IsWidget(relativeTo) then
        ArgError(2, "SetPoint", "a frame or a region expected")
    end
    if relativePoint ~= nil and not POINTS[relativePoint] then
        ArgError(3, "SetPoint", "unknown point " .. tostring(relativePoint))
    end
    if x ~= nil then CheckNumber(x, 4, "SetPoint") end
    if y ~= nil then CheckNumber(y, 5, "SetPoint") end
    local anchor = { point, relativeTo or self.parent, relativePoint or point, x or 0, y or 0 }
    for i = 1, #self.points do
        if self.points[i][1] == point then
            self.points[i] = anchor
            return
        end
    end
    self.points[#self.points + 1] = anchor
end
function Widget:GetPoint(i)
    local anchor = self.points[i or 1]
    if anchor then return unpack(anchor) end
end
function Widget:GetNumPoints() return #self.points end
function Widget:ClearAllPoints() self.points = {} end
function Widget:SetAllPoints(relativeTo)
    self.points = {}
    self:SetPoint("TOPLEFT", relativeTo or self.parent, "TOPLEFT")
    self:SetPoint("BOTTOMRIGHT", relativeTo or self.parent, "BOTTOMRIGHT")
end

function Widget:SetSize(width, height)
    CheckNumber(width, 1, "SetSize")
    CheckNumber(height, 2, "SetSize")
    self.width, self.height = width, height
end
function Widget:GetWidth() return self.width or 0 end
function Widget:GetScript(name) return self.scripts[name] end

-- The scale of a frame: the points and the sizes are counted in it. The size on the
-- screen is the product of the frame's scale and of its parents'
function Widget:SetScale(scale)
    CheckNumber(scale, 1, "SetScale")
    if not (scale > 0) then ArgError(1, "SetScale", "a scale is above 0, got " .. scale) end
    self.scale = scale
end
function Widget:GetScale() return self.scale or 1 end
function Widget:GetEffectiveScale()
    return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1)
end
function Widget:SetWidth(width) CheckNumber(width, 1, "SetWidth") self.width = width end
function Widget:SetHeight(height) CheckNumber(height, 1, "SetHeight") self.height = height end

-- Textures and texts, in a draw layer of their frame
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }

local function CheckLayer(layer, fname)
    if layer ~= nil and not LAYERS[layer] then
        ArgError(2, fname, "unknown draw layer " .. tostring(layer) .. " (BACKGROUND, BORDER, ARTWORK, OVERLAY, HIGHLIGHT)")
    end
end

-- A font object, given by its name or as it is
local function ToFont(font, n, fname)
    local value = font
    if type(font) == "string" then value = _G[font] end
    if not (IsWidget(value) and value.kind == "Font") then
        ArgError(n, fname, "unknown font object " .. tostring(font))
    end
    return value
end

function Widget:CreateTexture(name, layer)
    CheckLayer(layer, "CreateTexture")
    local texture = NewWidget("Texture", self)
    texture.layer = layer or "ARTWORK"
    self.regions[#self.regions + 1] = texture
    return texture
end

function Widget:CreateFontString(name, layer, template)
    CheckLayer(layer, "CreateFontString")
    local text = NewWidget("FontString", self)
    text.layer = layer or "ARTWORK"
    if template ~= nil then text.fontObject = ToFont(template, 3, "CreateFontString") end
    self.regions[#self.regions + 1] = text
    return text
end

function Widget:SetColorTexture(r, g, b, a)
    CheckColor("SetColorTexture", r, g, b, a)
    self.file, self.color, self.texCoord = nil, { r, g, b, a or 1 }, nil
end

-- SetTexture(file [, wrapH, wrapV]): a file path or a fileID
function Widget:SetTexture(file, wrapH)
    if file ~= nil and type(file) ~= "string" and type(file) ~= "number" then
        ArgError(1, "SetTexture", "file path or fileID expected, got " .. type(file))
    end
    if wrapH ~= nil and type(wrapH) ~= "string" and type(wrapH) ~= "boolean" then
        ArgError(2, "SetTexture", "wrap mode expected, got " .. type(wrapH))
    end
    self.file, self.color, self.texCoord = file, nil, nil
end

-- SetTexCoord(left, right, top, bottom): the part of the image to show, from 0 to 1
function Widget:SetTexCoord(...)
    local count = select("#", ...)
    if count ~= 4 and count ~= 8 then ArgError(1, "SetTexCoord", "4 or 8 numbers expected, got " .. count) end
    for i = 1, count do CheckNumber((select(i, ...)), i, "SetTexCoord") end
    self.texCoord = { ... }
end

function Widget:SetStatusBarTexture(file)
    if type(file) ~= "string" and type(file) ~= "number" then
        ArgError(1, "SetStatusBarTexture", "file path or fileID expected, got " .. type(file))
    end
    self.barFile = file
end
function Widget:SetStatusBarColor(r, g, b, a)
    CheckColor("SetStatusBarColor", r, g, b, a)
    self.barColor = { r, g, b, a or 1 }
end

-- Fonts: font objects and texts share these methods
function Widget:SetFont(path, size, flags)
    if type(path) ~= "string" then ArgError(1, "SetFont", "font file expected, got " .. type(path)) end
    CheckNumber(size, 2, "SetFont")
    if type(flags) ~= "string" then ArgError(3, "SetFont", "flags expected: \"\" for none, or \"OUTLINE\"...") end
    self.fontPath, self.fontSize, self.fontFlags = path, size, flags
    return true
end
function Widget:SetFontObject(font) self.fontObject = ToFont(font, 1, "SetFontObject") end
function Widget:SetNormalFontObject(font)
    self.fontObject = ToFont(font, 1, "SetNormalFontObject")
    if self.fontString then self.fontString.fontObject = self.fontObject end
end
function Widget:SetTextColor(r, g, b, a)
    CheckColor("SetTextColor", r, g, b, a)
    self.textColor = { r, g, b, a or 1 }
end
function Widget:SetShadowColor(r, g, b, a)
    CheckColor("SetShadowColor", r, g, b, a)
    self.shadowColor = { r, g, b, a or 1 }
end
function Widget:SetShadowOffset(x, y)
    CheckNumber(x, 1, "SetShadowOffset")
    CheckNumber(y, 2, "SetShadowOffset")
    self.shadowOffset = { x, y }
end
function Widget:SetJustifyH(justify)
    if justify ~= "LEFT" and justify ~= "CENTER" and justify ~= "RIGHT" then
        ArgError(1, "SetJustifyH", "LEFT, CENTER or RIGHT expected, got " .. tostring(justify))
    end
    self.justifyH = justify
end
function Widget:SetWordWrap(wrap) self.wordWrap = wrap and true or false end

function CreateFrame(frameType, name, parent, template)
    local frame = NewWidget(frameType, parent)
    if parent then parent.children[#parent.children + 1] = frame end
    if name then _G[name] = frame end   -- a named frame is also a global, like in WoW
    if template == "UIPanelButtonTemplate" then   -- the game's red button comes with its font
        frame:SetNormalFontObject("GameFontNormal")
    end
    return frame
end

-- CreateFont("Name"): a font object, also a global
function CreateFont(name)
    local font = NewWidget("Font")
    if name then _G[name] = font end
    return font
end

-- A few of the game's font objects
local function GameFont(name, size, r, g, b)
    local font = CreateFont(name)
    font:SetFont("Fonts\\FRIZQT__.TTF", size, "")
    font:SetTextColor(r, g, b)
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0, 1)
end
GameFont("GameFontNormal", 12, 1, 0.82, 0)
GameFont("GameFontNormalSmall", 10, 1, 0.82, 0)
GameFont("GameFontHighlight", 12, 1, 1, 1)
GameFont("GameFontHighlightSmall", 10, 1, 1, 1)

GameFont("GameFontNormalLarge", 16, 1, 0.82, 0)

-- The game's options: the pages the addons add, and the one opened last
Settings = { opened = nil }
function Settings.RegisterCanvasLayoutCategory(frame, name)
    if not IsWidget(frame) then ArgError(1, "RegisterCanvasLayoutCategory", "a frame expected") end
    return { frame = frame, name = name, GetID = function() return name end }
end
function Settings.RegisterAddOnCategory(category) Settings[category.name] = category end
function Settings.OpenToCategory(id)
    local category = Settings[id]
    if not category then ArgError(1, "OpenToCategory", "unknown category " .. tostring(id)) end
    Settings.opened = id
    category.frame:Show()
    category.frame.scripts.OnShow(category.frame)
end

-- The screen
UIParent = NewWidget("Frame")
UIParent.width, UIParent.height = 1024, 768

-- The minimap, in the top right corner of the screen
Minimap = NewWidget("Frame", UIParent)
Minimap.width, Minimap.height = 140, 140
function Minimap:GetCenter() return 934, 678 end

-- The game's tooltip: it keeps its owner and its lines
GameTooltip = NewWidget("GameTooltip", UIParent)
GameTooltip.shown = false
GameTooltip.lines = {}
function GameTooltip:SetOwner(owner, anchor)
    if not IsWidget(owner) then ArgError(1, "SetOwner", "a frame expected") end
    if type(anchor) ~= "string" or not anchor:match("^ANCHOR_") then ArgError(2, "SetOwner", "unknown anchor " .. tostring(anchor)) end
    self.owner, self.lines, self.shown = owner, {}, false
end
function GameTooltip:IsOwned(frame) return self.owner == frame end
function GameTooltip:SetText(text) self.lines = { text } end
function GameTooltip:AddLine(text, r, g, b)
    if type(text) ~= "string" then ArgError(1, "AddLine", "string expected, got " .. type(text)) end
    if r ~= nil then CheckColor("AddLine", r, g, b) end
    self.lines[#self.lines + 1] = text
end
function GameTooltip:Hide() self.shown, self.owner = false, nil end
function GameTooltip_Hide() GameTooltip:Hide() end

-- Slash commands: the addon puts its function in SlashCmdList.NAME
SlashCmdList = {}

-- Fake timers: TickTimers() moves the clock forward by 0.25 s and runs the
-- tickers whose time has come. The window's ticker (0.25 s) runs each time.
local TICK = 0.25
local tickers = {}
C_Timer = {}

local Ticker = {}
Ticker.__index = Ticker
function Ticker:Cancel() self.cancelled = true end

function C_Timer.NewTicker(interval, callback)
    local ticker = setmetatable({ interval = interval, callback = callback, nextTime = now + interval }, Ticker)
    tickers[#tickers + 1] = ticker
    return ticker
end

local function TickTimers()
    now = now + TICK
    local list = {}   -- a copy: a ticker can start or stop others
    for i = 1, #tickers do list[i] = tickers[i] end
    for i = 1, #list do
        local ticker = list[i]
        if not ticker.cancelled and ticker.nextTime <= now then
            ticker.nextTime = ticker.nextTime + ticker.interval
            ticker.callback(ticker)
        end
    end
end

-- Lets some seconds pass, 0.25 s at a time
local function Wait(seconds)
    for _ = 1, seconds / TICK do TickTimers() end
end

-- Sends an event to every frame that listens to it
local function FireEvent(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        local frame = list[i]
        local handler = frame.scripts.OnEvent
        if handler then handler(frame, event, ...) end
    end
end

----------------------------------------------------------------
-- Fake game meter (C_DamageMeter): the game adds up the damage itself,
-- keeps the finished fights, each with its own sessionID, and the overall total
----------------------------------------------------------------
local SESSION_OVERALL, SESSION_CURRENT = 0, 1   -- Enum.DamageMeterSessionType

local inCombat = false   -- in combat, the meter's numbers and names are secret
local bossFight = false  -- the group fights a boss, even if the player is dead
function InCombatLockdown() return inCombat end
-- Like the game: only in C_InstanceEncounter, the old global IsEncounterInProgress is gone
C_InstanceEncounter = { IsEncounterInProgress = function() return bossFight end }
local dead, inRaid, fighters = false, false, {}   -- fighters: the units of the group in combat
function UnitIsDeadOrGhost(unit) return dead end
function IsInRaid() return inRaid end
function GetNumGroupMembers() return 5 end
function UnitAffectingCombat(unit) return fighters[unit] or false end
local current            -- the fight in progress, or the last one: { name, actors, duration }
local overall            -- everything since the last reset, counted like a fight
local past = {}          -- the finished fights the game keeps, oldest first (+ id)
local nextID = 1         -- sessionID of the next finished fight
local reads = 0          -- how many times the addon read a fight

-- A fight: its actors for each meter type, byType[type] = { { name, class, total }, ... }, highest first
local function NewFight(name)
    return { name = name, byType = {}, duration = 0 }
end
current = NewFight("Current")
overall = NewFight("Overall")

C_Spell = {}

-- The name of a spell, nil for an unknown spellID
function C_Spell.GetSpellName(spellID)
    CheckNotSecret(spellID, 1, "GetSpellName")
    CheckNumber(spellID, 1, "GetSpellName")
    return SPELLS[spellID]
end

-- The icon of a spell: two values, like the game (the icon, and the icon before any change)
function C_Spell.GetSpellTexture(spellID)
    CheckNotSecret(spellID, 1, "GetSpellTexture")
    CheckNumber(spellID, 1, "GetSpellTexture")
    return SPELL_ICONS[spellID], SPELL_ICONS[spellID]
end

C_DamageMeter = {}

function C_DamageMeter.IsDamageMeterAvailable()
    return true, nil
end

-- Hides a value behind a secret, only in combat
local function HideInCombat(value)
    if inCombat then return MakeSecret(value) end
    return value
end

-- Builds a new session table from a fight at each call, like the game
local function BuildSession(fight, meterType)
    reads = reads + 1
    local actors = fight.byType[meterType] or {}
    local sources = {}
    for i = 1, #actors do
        local actor = actors[i]
        sources[i] = {
            sourceGUID = HideInCombat(actor.guid),
            name = HideInCombat(actor.name),
            -- Hidden in combat too: WoW Forever logged "attempt to compare local
            -- 'specIconID' (a secret number value)" (v0.12, in game)
            classFilename = actor.class and HideInCombat(actor.class),
            specIconID = HideInCombat(SPECS[actor.name] or 0),
            totalAmount = HideInCombat(actor.total),
            amountPerSecond = HideInCombat(fight.duration > 0 and actor.total / fight.duration or 0),
            isLocalPlayer = actor.name == UnitName("player"),
        }
    end
    return {
        combatSources = sources,
        maxAmount = HideInCombat(actors[1] and actors[1].total or 0),
        durationSeconds = HideInCombat(fight.duration),
    }
end

function C_DamageMeter.GetCombatSessionFromType(sessionType, meterType)
    CheckNumber(sessionType, 1, "GetCombatSessionFromType")
    CheckNumber(meterType, 2, "GetCombatSessionFromType")
    if sessionType == SESSION_OVERALL then return BuildSession(overall, meterType) end
    if sessionType == SESSION_CURRENT then return BuildSession(current, meterType) end
    error("session type " .. sessionType .. " is not simulated (0 = Overall, 1 = Current)", 2)
end

function C_DamageMeter.GetCombatSessionFromID(sessionID, meterType)
    CheckNumber(sessionID, 1, "GetCombatSessionFromID")
    CheckNumber(meterType, 2, "GetCombatSessionFromID")
    for i = 1, #past do
        if past[i].id == sessionID then return BuildSession(past[i], meterType) end
    end
end

-- Builds the spells of one player of a fight, like the game: a new table at each call
local function BuildSessionSource(fight, meterType, guid)
    reads = reads + 1
    local actor
    for _, a in ipairs(fight.byType[meterType] or {}) do
        if a.guid == guid then actor = a end
    end
    local spells = {}
    local list = actor and actor.spells or {}
    for i = 1, #list do
        local spell = list[i]
        spells[i] = {
            spellID = HideInCombat(spell.spellID),
            totalAmount = HideInCombat(spell.total),
            amountPerSecond = HideInCombat(fight.duration > 0 and spell.total / fight.duration or 0),
        }
    end
    return {
        combatSpells = spells,
        maxAmount = HideInCombat(list[1] and list[1].total or 0),
        totalAmount = HideInCombat(actor and actor.total or 0),
    }
end

function C_DamageMeter.GetCombatSessionSourceFromType(sessionType, meterType, guid)
    CheckNumber(sessionType, 1, "GetCombatSessionSourceFromType")
    CheckNumber(meterType, 2, "GetCombatSessionSourceFromType")
    CheckNotSecret(guid, 3, "GetCombatSessionSourceFromType")
    if sessionType == SESSION_OVERALL then return BuildSessionSource(overall, meterType, guid) end
    if sessionType == SESSION_CURRENT then return BuildSessionSource(current, meterType, guid) end
    error("session type " .. sessionType .. " is not simulated (0 = Overall, 1 = Current)", 2)
end

function C_DamageMeter.GetCombatSessionSourceFromID(sessionID, meterType, guid)
    CheckNumber(sessionID, 1, "GetCombatSessionSourceFromID")
    CheckNumber(meterType, 2, "GetCombatSessionSourceFromID")
    CheckNotSecret(guid, 3, "GetCombatSessionSourceFromID")
    for i = 1, #past do
        if past[i].id == sessionID then return BuildSessionSource(past[i], meterType, guid) end
    end
end

-- The finished fights: their sessionID is never secret, their name is in combat
function C_DamageMeter.GetAvailableCombatSessions()
    local list = {}
    for i = 1, #past do
        list[i] = { sessionID = past[i].id, name = HideInCombat(past[i].name), durationSeconds = past[i].duration }
    end
    return list
end

function C_DamageMeter.ResetAllCombatSessions()
    current = NewFight("Current")
    overall = NewFight("Overall")
    past = {}
    FireEvent("DAMAGE_METER_RESET")
end

-- Comparison for table.sort: highest total first
local function ByTotal(a, b)
    return a.total > b.total
end

-- Adds an amount to a player of a fight and to one of their spells, and keeps
-- the players and the spells sorted
local function AddTo(fight, meterType, name, class, amount, spellID)
    local actors = fight.byType[meterType]
    if not actors then
        actors = {}
        fight.byType[meterType] = actors
    end
    local actor
    for i = 1, #actors do
        if actors[i].name == name then actor = actors[i] end
    end
    if not actor then
        actor = { name = name, class = class, total = 0, guid = "Player-1-" .. name, spells = {} }
        actors[#actors + 1] = actor
    end
    actor.total = actor.total + amount
    table.sort(actors, ByTotal)

    local spell
    for i = 1, #actor.spells do
        if actor.spells[i].spellID == spellID then spell = actor.spells[i] end
    end
    if not spell then
        spell = { spellID = spellID, total = 0 }
        actor.spells[#actor.spells + 1] = spell
    end
    spell.total = spell.total + amount
    table.sort(actor.spells, ByTotal)
end

-- One amount counted by the game's meter: it updates the fight and the
-- overall total, and fires its event
local function Count(meterType, name, class, amount, spellID)
    AddTo(current, meterType, name, class, amount, spellID)
    AddTo(overall, meterType, name, class, amount, spellID)
    FireEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", meterType, 1)
end

-- Without a spellID: an auto attack, a Flash Heal, a Counterspell
local function Damage(name, class, amount, spellID)  Count(0, name, class, amount, spellID or 6603) end
local function Heal(name, class, amount, spellID)    Count(2, name, class, amount, spellID or 2061) end
local function Interrupt(name, class)                Count(5, name, class, 1, 2139) end

-- A new fight starts: the current session starts again from zero
local function StartFight(name)
    current = NewFight(name)
    inCombat = true
    FireEvent("PLAYER_REGEN_DISABLED")   -- the player enters combat
    FireEvent("DAMAGE_METER_CURRENT_SESSION_UPDATED")
end

-- The fight ends: the game keeps it in its list, and still shows it as the current one.
-- quiet: the game's meter sends no event, only PLAYER_REGEN_ENABLED comes
local function EndFight(duration, quiet)
    current.duration = duration
    overall.duration = overall.duration + duration   -- the total counts the time in combat
    current.id = nextID
    nextID = nextID + 1
    past[#past + 1] = current
    inCombat = false
    FireEvent("PLAYER_REGEN_ENABLED")    -- the player leaves combat
    if not quiet then
        FireEvent("DAMAGE_METER_COMBAT_SESSION_UPDATED", 0, current.id)
    end
end

-- The drawing of the window, in sim/window.html
local html = dofile("sim/html.lua")
html.Setup(TEXTURES, "sim/window.html")

-- The width of a text, with its own font
function Widget:GetStringWidth()
    local font = FontOf(self) or {}
    return html.TextWidth(self.text, font)
end

----------------------------------------------------------------
-- Load the addon like WoW does
----------------------------------------------------------------
local TOC = ADDON .. "/" .. ADDON .. ".toc"
local baseline   -- the globals that exist before the addon is loaded: the fake WoW

-- Runs every file of the .toc, gives back the saved variables, then logs in
-- and enters the world (reloading: after a /reload)
local function LoadAddon(saved, reloading)
    if not baseline then
        baseline = {}
        for key in pairs(_G) do baseline[key] = true end
    end
    for line in io.lines(TOC) do
        line = line:gsub("\r", "")   -- strip Windows line endings
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local path = ADDON .. "/" .. line:gsub("\\", "/")
            local chunk = assert(loadfile(path))   -- compile the file into a function
            chunk(ADDON, ns)                       -- call it with (name, ns): that's the "..."
        end
    end
    -- After the files, the game sets the saved variables read from the disk
    for name, value in pairs(saved or {}) do
        _G[name] = value
    end
    FireEvent("PLAYER_LOGIN")
    FireEvent("PLAYER_ENTERING_WORLD", not reloading, reloading or false)
end

-- The names listed after "## SavedVariables:" in the .toc
local function SavedVariableNames()
    local names = {}
    for line in io.lines(TOC) do
        local list = line:match("^## SavedVariables:%s*(.-)%s*$")
        if list then
            for name in list:gmatch("[^,%s]+") do names[#names + 1] = name end
        end
    end
    return names
end

local function Copy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, v in pairs(value) do copy[key] = Copy(v) end
    return copy
end

local function Wipe(t)
    for key in pairs(t) do t[key] = nil end
end

-- Like /reload: the game writes the saved variables to the disk, forgets
-- everything the addon created, then loads it again
local function Reload()
    local saved = {}
    for _, name in ipairs(SavedVariableNames()) do
        saved[name] = Copy(_G[name])
    end
    for key in pairs(_G) do
        if not baseline[key] then _G[key] = nil end   -- the addon's globals
    end
    Wipe(listeners)
    Wipe(tickers)
    Wipe(SlashCmdList)
    Wipe(UIParent.children)
    Wipe(Minimap.children)
    GameTooltip:Hide()
    ns = {}
    LoadAddon(saved, true)
end

----------------------------------------------------------------
-- Scenario
----------------------------------------------------------------

-- Prints what the window shows: its title and every visible bar
local function DumpWindow()
    local window = MiniMeterWindow
    if not window.shown then
        print("[window hidden]")
        return
    end
    print("[" .. tostring(window.title.text) .. "]")   -- nil: never drawn yet
    for i = 1, #window.bars do
        local bar = window.bars[i]
        if bar.shown then
            local fill = bar.max > 0 and bar.value / bar.max or 0
            local pct = bar.pct and bar.pct.text or ""
            print(string.format("  %-12s %-14s %-6s bar %3d%%", bar.left.text, bar.right.text, pct, fill * 100))
        end
    end
end

-- Compares what the scenario got with what it expects, and counts the failures
local failures = 0
local function Show(value)
    if value == "" then return '""' end   -- an empty text
    return tostring(value)
end
local function Check(what, got, expected)
    if got ~= expected then
        failures = failures + 1
        print(string.format("  FAIL %s: got %s, expected %s", what, Show(got), Show(expected)))
    end
end

-- Checks the title of the window, the name on its first bar (nil = no bar shown),
-- and, if given, the text on the right of the first bar
local function CheckWindow(title, firstBar, firstRight)
    local window = MiniMeterWindow
    Check("title", window.title.text, title)
    local bar = window.bars[1]
    local shown = bar and bar.shown
    Check("first bar", shown and bar.left.text or nil, firstBar)
    if firstRight ~= nil then
        Check("first bar, right", shown and bar.right.text or nil, firstRight)
    end
end

-- Checks the % on bar i ("" = none), and that the numbers make room for it
local function CheckPercent(i, expected)
    local bar = MiniMeterWindow.bars[i]
    Check("% on bar " .. i, bar and bar.pct and bar.pct.text, expected)
    if not (bar and bar.right) then return end
    local _, _, _, x = bar.right:GetPoint()
    local room = x ~= nil and x < -10
    Check("numbers of bar " .. i .. " moved left for the %", room, expected ~= "")
end

-- Checks the icon of bar i: a fileID, "class WARRIOR" (the sheet of class icons) or "grey"
local function CheckIcon(i, expected)
    local bar = MiniMeterWindow.bars[i]
    local icon = bar and bar.icon
    local got
    if not icon then
        got = nil
    elseif icon.color then
        got = "grey"
    elseif type(icon.file) == "string" and icon.file:upper() == "INTERFACE\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES" then
        got = "class sheet, but no class at these coordinates"
        for class, c in pairs(CLASS_ICON_TCOORDS) do
            local t = icon.texCoord
            if t and t[1] == c[1] and t[2] == c[2] and t[3] == c[3] and t[4] == c[4] then got = "class " .. class end
        end
    else
        got = icon.file
    end
    Check("icon of bar " .. i, got, expected)
end

-- Draws the window as it is now in sim/window.html
local function Snapshot(caption)
    html.Snapshot(caption, MiniMeterWindow)
end

-- Clicks a button of the window, then lets the window refresh
local function Click(name)
    local button = MiniMeterWindow[name]
    assert(button, "the window has no " .. name)
    button.scripts.OnClick(button, "LeftButton", false)
    TickTimers()
end

-- Turns the mouse wheel over the window (1 = up, -1 = down), then lets the window refresh
local function Wheel(delta)
    print(delta > 0 and "-- wheel up" or "-- wheel down")
    local handler = MiniMeterWindow.scripts.OnMouseWheel
    assert(handler, "the window has no OnMouseWheel script")
    handler(MiniMeterWindow, delta)
    TickTimers()
end

-- Right-clicks the window with the mouse over bar i (nil = not over a bar),
-- then lets the window refresh
local function RightClick(i)
    print(i and ("-- right-click on bar " .. i) or "-- right-click")
    local window = MiniMeterWindow
    local handler = window.scripts.OnMouseUp
    assert(handler, "the window has no OnMouseUp script")
    local bar = i and window.bars[i]
    if bar then bar.mouseOver = true end
    handler(window, "RightButton")
    if bar then bar.mouseOver = false end
    TickTimers()
end

-- The player goes into a zone (type "none" = the open world, else an instance):
-- a loading screen, then PLAYER_ENTERING_WORLD
local function EnterZone(name, zoneType, id)
    print("-- enters " .. name)
    zone = { name = name, type = zoneType, id = id }
    FireEvent("PLAYER_ENTERING_WORLD", false, false)
    TickTimers()
end

-- Is the question "Reset the meter?" shown?
local function PopupShown()
    return ns.resetQuestion.shown and "MINIMETER_RESET" or nil
end

-- Clicks a button of the question ("button1" = Yes or "button2" = No), then lets the window refresh
local function ClickPopup(button)
    if not PopupShown() then
        Check("a popup to click", nil, "MINIMETER_RESET")
        return
    end
    local clicked = button == "button1" and ns.resetQuestion.yes or ns.resetQuestion.no
    print("-- popup: click " .. tostring(clicked:GetText()))
    clicked.scripts.OnClick(clicked, "LeftButton")
    TickTimers()
end

-- Types a slash command like "/mm healing", then lets the window refresh.
-- The game finds the command in the SLASH_NAME1, SLASH_NAME2... globals,
-- and calls SlashCmdList.NAME with the rest of the line.
local function Slash(line)
    print("> " .. line)
    local command, rest = line:match("^(%S+)%s*(.*)$")
    for name, handler in pairs(SlashCmdList) do
        for i = 1, 9 do
            if _G["SLASH_" .. name .. i] == command then
                handler(rest)
                TickTimers()
                return
            end
        end
    end
    error("unknown slash command " .. command)
end

-- First session: nothing saved yet
LoadAddon()
Check("first session: mode saved", MiniMeterDB.mode, "damage")
Check("first session: shown saved", MiniMeterDB.shown, true)
Check("no popup at login, in the open world", PopupShown(), nil)
Check("the meter is not read during the login", reads, 0)

-- Fight 1, then fight 2: in combat, the window only gets secret values
StartFight("Training Dummy")
Damage("Tester", "MAGE", 600, 133)   -- Fireball
Damage("Tester", "MAGE", 400, 116)   -- Frostbolt
Damage("Friend", "WARRIOR", 500)
EndFight(5)

StartFight("Hogger")
Damage("Tester", "MAGE", 500, 133)
Damage("Tester", "MAGE", 300, 116)
Damage("Friend", "WARRIOR", 2000)
Heal("Healer", "PRIEST", 1200)
Interrupt("Tester", "MAGE")
Interrupt("Friend", "WARRIOR")
Interrupt("Friend", "WARRIOR")
current.duration = 4   -- 4 seconds into the fight
TickTimers()
DumpWindow()
Snapshot("In combat: no % (the amounts are secret)")
CheckWindow("Damage: Current", "1. Friend", "2,000 (500.0)")
CheckPercent(1, "")

print("-- the flat style")
local bar = MiniMeterWindow.bars[1]
Check("bar texture: plain white", tostring(bar.barFile):upper(), "INTERFACE\\BUTTONS\\WHITE8X8")
Check("bar color with its alpha", bar.barColor and bar.barColor[4] < 1, true)
Check("font object MiniMeterFont", MiniMeterFont ~= nil and MiniMeterFont.kind == "Font", true)
Check("font file", MiniMeterFont and tostring(MiniMeterFont.fontPath):upper(), "FONTS\\ARIALN.TTF")
Check("bars use MiniMeterFont", MiniMeterFont ~= nil and bar.left.fontObject == MiniMeterFont, true)
Check("title uses MiniMeterFont", MiniMeterFont ~= nil and MiniMeterWindow.title.fontObject == MiniMeterFont, true)
Check("names justified left", bar.left.justifyH, "LEFT")
Check("name of bar 1 has room (anchored to the numbers)", html.Rect(bar.left).width > 30, true)
local window = html.Rect(MiniMeterWindow)
local barRect = html.Rect(bar)
Check("bar 1 goes to the right edge of the window", barRect.left + barRect.width, window.left + window.width)
if bar.icon then
    local icon = html.Rect(bar.icon)
    Check("icon 1 is a square as high as the bar", icon.width == barRect.height and icon.height == barRect.height, true)
    Check("icon 1 is just left of the bar", icon.left + icon.width, barRect.left)
end
-- In combat the class and the spec are secret: a grey square for Friend,
-- and our own class for Tester (UnitClass knows it)
CheckIcon(1, "grey")
CheckIcon(2, "class MAGE")
Check("bar 1 grey in combat (class hidden)", bar.barColor and bar.barColor[1], 0.5)
EndFight(10)

-- Nothing changed in the game's meter: the window must not read it again
TickTimers()
local before = reads
TickTimers()
TickTimers()
print(reads - before .. " reads while nothing changed (expected: 0)")
Check("reads while nothing changed", reads - before, 0)

print("-- < < < : back to the oldest fight, the third click does nothing")
Click("prevButton")
Click("prevButton")
Click("prevButton")
DumpWindow()
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- > > : back to the current fight, now finished: each one's share")
Click("nextButton")
Click("nextButton")
DumpWindow()
Snapshot("After the fight: each one's share")
CheckWindow("Damage: Current", "1. Friend")
CheckPercent(1, "71.4%")
CheckPercent(2, "28.6%")

print("-- > > : the overall total of both fights, the second click does nothing")
Click("nextButton")
Click("nextButton")
DumpWindow()
CheckWindow("Damage: Overall", "1. Friend", "2,500 (166.7)")
CheckPercent(1, "58.1%")

Wheel(1)    -- up: the fight before, the current one
CheckWindow("Damage: Current", "1. Friend")
Wheel(-1)   -- down: the overall total again
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")
CheckWindow("Damage: Current", "1. Friend")
Slash("/mm overall")
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")

print("-- spells: right-click on Tester's bar, the second one")
RightClick(2)
DumpWindow()
Snapshot("Right-click: the spells of Tester")
CheckWindow("Tester: Current", "1. Fireball", "500 (50.0)")
CheckPercent(1, "62.5%")
CheckIcon(1, SPELL_ICONS[133])
CheckIcon(2, SPELL_ICONS[116])
Click("prevButton")   -- the same player, in the fights before
Click("prevButton")
DumpWindow()
CheckWindow("Tester: Training Dummy (1/2)", "1. Fireball", "600 (120.0)")
Slash("/mm overall")
CheckWindow("Tester: Overall", "1. Fireball", "1,100 (73.3)")
RightClick()          -- anywhere: back to the players
CheckWindow("Damage: Overall", "1. Friend")
RightClick()          -- not on a bar: nothing happens
CheckWindow("Damage: Overall", "1. Friend")
Slash("/mm current")

print("-- modes: healing, then interrupts (no amount per second)")
Slash("/mm healing")
DumpWindow()
CheckWindow("Healing: Current", "1. Healer", "1,200 (120.0)")
Slash("/mm interrupts")
DumpWindow()
CheckWindow("Interrupts: Current", "1. Friend", "2")
CheckPercent(1, "66.7%")
Slash("/mm what")   -- unknown word: the help, and the mode doesn't change
CheckWindow("Interrupts: Current", "1. Friend")
Slash("/mm DAMAGE")   -- capitals work too
CheckWindow("Damage: Current", "1. Friend")

print("-- fight 3 starts while Tester's spells in fight 1 are shown:")
print("-- back to the players, and the window stays on fight 1")
Click("prevButton")
Click("prevButton")
RightClick(1)
CheckWindow("Tester: Training Dummy (1/2)", "1. Fireball")
StartFight("Ragnaros")
Damage("Tester", "MAGE", 300, 133)
TickTimers()
DumpWindow()
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- right-click in combat: the game hides who it is, nothing happens")
RightClick(1)
CheckWindow("Damage: Training Dummy (1/2)", "1. Tester")

print("-- /mm overall during fight 3: the total adds it live")
Slash("/mm overall")
CheckWindow("Damage: Overall", "1. Friend")   -- Friend 2500, Tester 2100
Damage("Tester", "MAGE", 500, 133)
TickTimers()
DumpWindow()
CheckWindow("Damage: Overall", "1. Tester", "2,600 (173.3)")
CheckPercent(1, "")   -- in combat

print("-- Reset: everything is emptied, back to the current fight")
Click("resetButton")
DumpWindow()
CheckWindow("Damage: Current", nil)
Slash("/mm overall")
CheckWindow("Damage: Overall", nil)   -- the total too
Slash("/mm current")
EndFight(8)

print("-- a new fight: a spec icon, a class icon when there is no spec,")
print("-- a grey square for a pet, and a long name stops before the numbers")
StartFight("Onyxia")
Damage("Tester", "MAGE", 2400, 133)
Damage("Friend", "WARRIOR", 1800)
Damage("Water Elemental", nil, 900, 116)   -- a pet: no class
Damage("Healer", "PRIEST", 600, 133)
Damage("Bartholomew-ArgentDawn", "WARRIOR", 300)
EndFight(30)
TickTimers()
DumpWindow()
Snapshot("After a fight: spec, class, pet, long name")
CheckWindow("Damage: Current", "1. Tester", "2,400 (80.0)")
CheckPercent(1, "40.0%")
CheckPercent(5, "5.0%")
CheckIcon(1, SPECS.Tester)
CheckIcon(2, "class WARRIOR")
CheckIcon(3, "grey")
Check("a long name stops before the numbers (2 points)", MiniMeterWindow.bars[5].left:GetNumPoints(), 2)

print("-- hide, show, and the window's position")
Slash("/mm healing")
window = MiniMeterWindow
window:ClearAllPoints()   -- the player drags the window there
window:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -50)
window.scripts.OnDragStop(window)
Check("position saved", MiniMeterDB.point, "TOPLEFT")
Check("position saved, x", MiniMeterDB.x, 100)

Slash("/mm hide")
DumpWindow()
Check("hidden", window.shown, false)
before = reads
Heal("Healer", "PRIEST", 400)   -- the meter changes while the window is hidden
TickTimers()
Check("reads while hidden", reads - before, 0)
Slash("/mm")   -- no word: show or hide
DumpWindow()
Check("shown again", window.shown, true)
CheckWindow("Healing: Current", "1. Healer")
Slash("/mm hide")

print("-- /reload: the settings come back")
Reload()
window = MiniMeterWindow
DumpWindow()
Check("after /reload: hidden", window.shown, false)
local point, _, relativePoint, x, y = window:GetPoint()
Check("after /reload: position", string.format("%s %s %d %d", tostring(point), tostring(relativePoint), x or 0, y or 0), "TOPLEFT TOPLEFT 100 -50")
Slash("/mm show")
DumpWindow()
CheckWindow("Healing: Current", "1. Healer")

print("-- a new instance: MiniMeter offers to reset the meter, No keeps everything")
Slash("/mm damage")
EnterZone("The Deadmines", "party", 36)
Check("popup in a new instance", PopupShown(), "MINIMETER_RESET")
Check("popup text", ns.resetQuestion.text.text, "MiniMeter: you entered The Deadmines.\nReset the meter?")
Check("popup buttons", ns.resetQuestion.yes:GetText() .. "/" .. ns.resetQuestion.no:GetText(), "Yes/No")
Check("instance saved", MiniMeterDB.lastInstance, 36)
ClickPopup("button2")
CheckWindow("Damage: Current", "1. Tester")

print("-- /reload in the same instance: no question")
Reload()
Check("no popup after /reload in the same instance", PopupShown(), nil)

print("-- out to the open world, then back in the same instance: no question")
EnterZone("Westfall", "none", 0)
Check("no popup in the open world", PopupShown(), nil)
EnterZone("The Deadmines", "party", 36)
Check("no popup back in the same instance", PopupShown(), nil)

print("-- back in the same instance after 5 minutes away: a new run, the question again")
EnterZone("Westfall", "none", 0)
now = now + 301
EnterZone("The Deadmines", "party", 36)
Check("popup for a new run after 5 minutes", PopupShown(), "MINIMETER_RESET")
ClickPopup("button2")

print("-- the instance is reset, then back in at once: a new run, the question again")
EnterZone("Westfall", "none", 0)
FireEvent("CHAT_MSG_SYSTEM", "The Deadmines has been reset.")
EnterZone("The Deadmines", "party", 36)
Check("popup for a new run after a reset", PopupShown(), "MINIMETER_RESET")
ClickPopup("button2")

print("-- another message in the chat: not a reset, back in at once: no question")
EnterZone("Westfall", "none", 0)
FireEvent("CHAT_MSG_SYSTEM", "You are now away.")
EnterZone("The Deadmines", "party", 36)
Check("no popup after another system message", PopupShown(), nil)

print("-- another instance: Yes empties the meter")
EnterZone("Wailing Caverns", "party", 43)
Check("popup in another instance", PopupShown(), "MINIMETER_RESET")
ClickPopup("button1")
CheckWindow("Damage: Current", nil)
Check("instance saved", MiniMeterDB.lastInstance, 43)

print("-- a fight ends and the game's meter sends no event: the % shows up anyway")
StartFight("Mutanus")
Damage("Tester", "MAGE", 300, 133)
Damage("Friend", "WARRIOR", 100)
TickTimers()
CheckPercent(1, "")
EndFight(10, true)
TickTimers()
DumpWindow()
CheckPercent(1, "75.0%")

print("-- the question left without an answer: it goes away with the loading screen")
EnterZone("Stratholme", "party", 329)
Check("the question is asked", PopupShown(), "MINIMETER_RESET")
local kept = #C_DamageMeter.GetAvailableCombatSessions()
EnterZone("Eastern Plaguelands", "none", 0)
Check("left without an answer: no question outside", PopupShown(), nil)
Check("nothing was reset", #C_DamageMeter.GetAvailableCombatSessions(), kept)
EnterZone("Stratholme", "party", 329)
Check("back inside: asked again", PopupShown(), "MINIMETER_RESET")
EnterZone("Stratholme", "party", 329)
Check("a teleporter inside keeps the question", PopupShown(), "MINIMETER_RESET")
ClickPopup("button2")
EnterZone("Eastern Plaguelands", "none", 0)
EnterZone("Stratholme", "party", 329)
Check("answered No, back soon: not asked again", PopupShown(), nil)
EnterZone("Eastern Plaguelands", "none", 0)

print("-- a new instance with an empty meter: nothing to reset, no question")
Click("resetButton")
EnterZone("Shadowfang Keep", "party", 33)
Check("no popup with an empty meter", PopupShown(), nil)
Check("instance saved without the question", MiniMeterDB.lastInstance, 33)

----------------------------------------------------------------
-- v0.16 to v0.21: the Mode button, the separators, the glow, the size
----------------------------------------------------------------
window = MiniMeterWindow

-- The lines of the game's tooltip, in one text; nil when it's hidden
local function Tooltip()
    if GameTooltip.shown then return table.concat(GameTooltip.lines, " | ") end
end

print("-- separators in combat, when the game refuses secrets: plain digits")
StartFight("Cookie")
Damage("Tester", "MAGE", 1234567, 133)
TickTimers()
CheckWindow("Damage: Current", "1. Tester", "1,234,567 (0.0)")
breakUpSecrets = false
Damage("Tester", "MAGE", 1, 133)
TickTimers()
CheckWindow("Damage: Current", "1. Tester", "1234568 (0.0)")
breakUpSecrets = true
EndFight(10)
TickTimers()
CheckWindow("Damage: Current", "1. Tester", "1,234,568 (123456.8)")

print("-- the Mode button: every mode, then back to the first, and its tooltip follows")
local modeButton = window.modeButton
modeButton.scripts.OnEnter(modeButton)
Check("tooltip of the Mode button", Tooltip(), "Showing: Damage | Click: Healing")
for _, label in ipairs({ "Healing", "Absorbs", "Interrupts", "Dispels", "Taken", "Damage" }) do
    Click("modeButton")
    Check("mode after a click", window.title.text, label .. ": Current")
end
Check("tooltip after a full turn", Tooltip(), "Showing: Damage | Click: Healing")
modeButton.scripts.OnLeave(modeButton)
Check("tooltip hidden when the mouse leaves", Tooltip(), nil)

print("-- the glow: every level, values out of range, then kept after /reload")
for level, flags in pairs({ [0] = "", [1] = "", [2] = "OUTLINE", [3] = "OUTLINE", [4] = "THICKOUTLINE" }) do
    Slash("/mm glow " .. level)
    Check("glow " .. level .. " saved", MiniMeterDB.glow, level)
    Check("glow " .. level .. " flags", MiniMeterFont.fontFlags, flags)
    CheckWindow("Damage: Current", "1. Tester", "1,234,568 (123456.8)")
    for _, name in ipairs({ "resetButton", "nextButton", "prevButton", "modeButton" }) do
        local button = window[name]
        Check(name .. " has room around its text, glow " .. level, button.width - button:GetFontString():GetStringWidth() >= 6, true)
    end
end
Slash("/mm glow 99")
Check("glow 99: the strongest", MiniMeterDB.glow, 4)
Slash("/mm glow")
Check("glow alone: after the strongest, none", MiniMeterDB.glow, 0)
Slash("/mm glow -3")
Check("glow -3: none", MiniMeterDB.glow, 0)
Slash("/mm glow 3")

-- Where the window's first point is on the screen: its gap, in the screen's scale
local function Gap()
    local _, _, _, x, y = window:GetPoint()
    return string.format("%.3f %.3f", x * window:GetScale(), y * window:GetScale())
end

print("-- the size: /mm scale and Ctrl + wheel, within the limits, without moving")
local gap = Gap()
Slash("/mm scale 130")
Check("scale 130", window:GetScale(), 1.3)
Check("the window didn't move", Gap(), gap)
CheckWindow("Damage: Current", "1. Tester", "1,234,568 (123456.8)")
Slash("/mm scale 80%")
Check("scale 80%", MiniMeterDB.scale, 80)
Slash("/mm scale abc")
Check("not a number: nothing changes", MiniMeterDB.scale, 80)
Slash("/mm scale 9999")
Check("scale 9999: the biggest", MiniMeterDB.scale, 250)
Slash("/mm scale 1")
Check("scale 1: the smallest", MiniMeterDB.scale, 50)
ctrlDown = true
Wheel(1)
ctrlDown = false
Check("Ctrl + wheel up: 5% bigger", MiniMeterDB.scale, 55)
CheckWindow("Damage: Current", "1. Tester")   -- and not another fight
Check("still at the same place", Gap(), gap)

print("-- a size or glow change rewrites the texts at once, without waiting for the ticker")
ctrlDown = true
window.scripts.OnMouseWheel(window, 1)
ctrlDown = false
CheckWindow("Damage: Current", "1. Tester", "1,234,568 (123456.8)")
SlashCmdList.MINIMETER("glow 4")
CheckWindow("Damage: Current", "1. Tester", "1,234,568 (123456.8)")
SlashCmdList.MINIMETER("glow 3")
SlashCmdList.MINIMETER("scale 55")
Reload()
window = MiniMeterWindow
Check("after /reload: size", window:GetScale(), 0.55)
Check("after /reload: same place", Gap(), gap)
Check("after /reload: glow", MiniMeterFont.fontFlags, "OUTLINE")
Slash("/mm scale 100")
Slash("/mm glow 2")

print("-- settings saved by v0.15: no glow nor size yet, the defaults fill them")
MiniMeterDB.glow, MiniMeterDB.scale = nil, nil
Reload()
window = MiniMeterWindow
Check("default glow", MiniMeterDB.glow, 2)
Check("default size", window:GetScale(), 1)
TickTimers()
window.title:SetText("Damage: Training Dummy (1/2)")
Check("the name of a past fight fits in the title", html.Rect(window.title).width >= window.title:GetStringWidth(), true)
ns.dirty = true
TickTimers()

print("-- the minimap button: clicks, tooltip, drag")
local mini = MiniMeterMinimapButton
Check("minimap button shown", mini.shown, true)
mini.scripts.OnEnter(mini)
mini.scripts.OnClick(mini, "RightButton")
Check("right-click: the next mode", MiniMeterDB.mode, "healing")
Check("its tooltip follows", GameTooltip.lines[2], "Showing: Healing")
mini.scripts.OnLeave(mini)
Slash("/mm damage")
mini.scripts.OnClick(mini, "LeftButton")
Check("left-click: hidden", window.shown, false)
mini.scripts.OnClick(mini, "LeftButton")
Check("left-click again: shown", window.shown, true)
mini.scripts.OnDragStart(mini)
mouseX, mouseY = 934, 900   -- right above the middle of the map
mini.scripts.OnUpdate(mini)
mini.scripts.OnDragStop(mini)
Check("dragged to the top of the map", MiniMeterDB.minimapAngle, 90)
Check("the drag is over", mini.scripts.OnUpdate, nil)
Slash("/mm minimap")
Check("/mm minimap hides it", mini.shown, false)
Reload()
window = MiniMeterWindow
Check("still hidden after /reload", MiniMeterMinimapButton.shown, false)
Slash("/mm minimap")
Check("/mm minimap shows it again", MiniMeterMinimapButton.shown, true)
MiniMeter_OnCompartmentClick()
Check("addon compartment: hidden", window.shown, false)
MiniMeter_OnCompartmentClick()

print("-- the lock: no drag, no Ctrl + wheel; the wheel alone still works")
local function Drag() window.scripts.OnDragStart(window) end
Drag()
Check("unlocked by default: it moves", window.moves, 1)
window.scripts.OnDragStop(window)
Slash("/mm lock")
Drag()
Check("locked: it does not move", window.moves, 1)
ctrlDown = true
Wheel(1)
ctrlDown = false
Check("locked: Ctrl + wheel does nothing", MiniMeterDB.scale, 100)
Slash("/mm scale 110")
Check("locked: /mm scale still works", MiniMeterDB.scale, 110)
Slash("/mm scale 100")
Reload()
window = MiniMeterWindow
Check("still locked after /reload", MiniMeterDB.locked, true)
Slash("/mm lock")
Drag()
Check("unlocked: it moves", window.moves, 1)

print("-- auto-hide: 10 s after the fight, not under the mouse, back at the next fight")
Wait(20)
Check("off by default: always shown", window.shown, true)
Slash("/mm autohide")
Wait(5)
Check("just turned on: still shown", window.shown, true)
Wait(6)
Check("then hidden", window.shown, false)
Check("still wanted", MiniMeterDB.shown, true)
window.mouseOver = true
Wait(2)
Check("the mouse over a hidden window does not show it", window.shown, false)
window.mouseOver = false
StartFight("Onyxia")
Damage("Tester", "MAGE", 700, 133)
TickTimers()
Check("a fight starts: shown", window.shown, true)
CheckWindow("Damage: Current", "1. Tester")
Wait(30)
Check("a long fight: still shown", window.shown, true)
EndFight(30)
Wait(8)
Check("8 s after the fight: still shown", window.shown, true)
window.mouseOver = true
Wait(15)
Check("the mouse over it: still shown", window.shown, true)
window.mouseOver = false
Wait(9)
Check("9 s after the mouse left: still shown", window.shown, true)
Wait(2)
Check("then hidden again", window.shown, false)

print("-- auto-hide and clicks: they last until the next fight")
Slash("/mm")
Check("/mm: shown for a moment", window.shown, true)
Wait(11)
Check("then hidden by itself", window.shown, false)
Slash("/mm")
Slash("/mm")
Check("/mm twice: hidden", window.shown, false)
StartFight("Ragnaros")
TickTimers()
Check("the next fight shows it", window.shown, true)
MiniMeterMinimapButton.scripts.OnClick(MiniMeterMinimapButton, "LeftButton")
Wait(5)
Check("hidden by a click in a fight: stays hidden", window.shown, false)
bossFight = true
EndFight(10)
Wait(15)
Check("dead, the boss still fights: stays hidden", window.shown, false)
MiniMeterMinimapButton.scripts.OnClick(MiniMeterMinimapButton, "LeftButton")
Wait(30)
Check("dead, the boss still fights: shown after a click", window.shown, true)
bossFight = false
Wait(11)
Check("the boss fight is over: hidden", window.shown, false)
StartFight("Nefarian")
TickTimers()
Check("the fight after: shown", window.shown, true)
Slash("/mm hide")
Wait(2)
Check("/mm hide in a fight: hidden for good", window.shown, false)
EndFight(5)
StartFight("C'Thun")
Wait(2)
Check("even in the next fight", window.shown, false)
Slash("/mm show")
Check("/mm show brings it back", window.shown, true)
EndFight(5)
Reload()
window = MiniMeterWindow
Check("/reload out of combat: hidden", window.shown, false)
inCombat = true
Reload()
window = MiniMeterWindow
Check("/reload in combat: shown", window.shown, true)
Slash("/mm options")
Check("no options in combat", Settings.opened, nil)
inCombat = false

print("-- dead: the window stays while the group fights, boss or not")
for _, unit in ipairs({ "party3", "raid5" }) do
    inRaid = unit:match("^raid") ~= nil
    StartFight("Trash")
    TickTimers()
    fighters[unit] = true
    dead = true
    EndFight(5)
    Wait(40)
    Check("dead, " .. unit .. " fights: still shown", window.shown, true)
    fighters[unit] = nil
    Wait(8)
    Check("the group's fight is over: shown a moment", window.shown, true)
    Wait(3)
    Check("then hidden", window.shown, false)
    dead = false
end
fighters.raid2 = true
Wait(2)
Check("alive, out of the fight of another player: hidden", window.shown, false)
dead = true
fighters.raid2 = MakeSecret(true)
Wait(2)
Check("a secret answer: no error", window.shown, false)
fighters.raid2, dead, inRaid = nil, false, false

print("-- the options page: the boxes show the settings, and change them")
local mini2 = MiniMeterMinimapButton
shiftDown = true
mini2.scripts.OnClick(mini2, "LeftButton")
shiftDown = false
Check("Shift + click on the minimap button opens it", Settings.opened, "MiniMeter Forever")
local boxes = ns.optionsPage.checks
Check("box: unlocked", boxes[1]:GetChecked(), false)
Check("box: auto-hide", boxes[2]:GetChecked(), true)
Check("box: minimap", boxes[3]:GetChecked(), true)
local function Tick(i, on)
    boxes[i]:SetChecked(on)
    boxes[i].scripts.OnClick(boxes[i])
end
Tick(1, true)
Check("locked from the page", MiniMeterDB.locked, true)
Tick(1, false)
Check("unlocked from the page", MiniMeterDB.locked, false)
Wait(11)
Tick(2, false)
Check("auto-hide off: back at once", window.shown, true)
Wait(30)
Check("auto-hide off: stays", window.shown, true)
Tick(3, false)
Check("minimap button hidden from the page", mini2.shown, false)
Tick(3, true)
Check("and back", mini2.shown, true)

print("Window drawn in sim/window.html: open it in a browser")
print(failures == 0 and "All checks passed" or failures .. " check(s) failed")
