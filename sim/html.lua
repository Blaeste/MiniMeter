-- sim/html.lua: draws the fake window as an HTML page, to see the addon's look
-- without the game. Loaded by sim.lua, which gives it the fake textures.
--
-- What it knows how to draw: frames, color textures, the plain white texture,
-- status bars, texts with their font, shadow and justification, buttons.
-- The icons of the game are drawn as a colored square with two letters.

local M = {}

local textures = {}    -- fileID -> { two letters, CSS color }, from sim.lua
local snapshots = {}   -- the HTML of each snapshot, in order
local path             -- where the page is written

function M.Setup(fakeTextures, outputPath)
    textures = fakeTextures
    path = outputPath
end

----------------------------------------------------------------
-- Positions: WoW places each widget with points; here each widget gets a
-- rectangle { left, bottom, width, height }, y going up like in WoW
----------------------------------------------------------------
local HORIZONTAL = {
    TOPLEFT = "left", LEFT = "left", BOTTOMLEFT = "left",
    TOP = "center", CENTER = "center", BOTTOM = "center",
    TOPRIGHT = "right", RIGHT = "right", BOTTOMRIGHT = "right",
}
local VERTICAL = {
    BOTTOMLEFT = "low", BOTTOM = "low", BOTTOMRIGHT = "low",
    LEFT = "middle", CENTER = "middle", RIGHT = "middle",
    TOPLEFT = "high", TOP = "high", TOPRIGHT = "high",
}

-- Width of a text in Arial Narrow, in ems: close enough to place what is anchored to it
local function TextWidth(text, size, path)
    local width = 0
    for char in tostring(text or ""):gmatch(".") do
        if char:match("%d") then width = width + 0.456
        elseif char:match("[%s%.,:;]") then width = width + 0.228
        elseif char:match("[%(%)]") then width = width + 0.273
        elseif char == "%" then width = width + 0.73
        elseif char:match("%u") then width = width + 0.6
        else width = width + 0.43 end
    end
    if path and path:upper():find("FRIZQT") then width = width * 1.2 end
    return width * size
end

-- The same for sim.lua, with the font of the text: an outline makes each letter wider
function M.TextWidth(text, font)
    local width = TextWidth(text, font.fontSize or 12, font.fontPath)
    local flags = font.fontFlags or ""
    local edge = flags:find("THICKOUTLINE") and 2 or flags:find("OUTLINE") and 1 or 0
    return width + edge * 0.5 * #tostring(text or "")
end

local function FontOf(widget)
    if widget.fontPath then return widget end
    return widget.fontObject or {}
end

-- One axis: low edge, high edge, middle, size -> start, size, and which edge holds it
local function Axis(low, high, middle, size)
    if low and high then return low, high - low, "both" end
    if low and size then return low, size, "low" end
    if high and size then return high - size, size, "high" end
    if middle and size then return middle - size / 2, size, "middle" end
    if low and middle then return low, 2 * (middle - low), "both" end
    if high and middle then return 2 * middle - high, 2 * (high - middle), "both" end
    return low or high or middle or 0, size or 0, "low"
end

local rects   -- rectangle of each widget, computed once per snapshot

local function Rect(widget)
    local rect = rects[widget]
    if rect == "busy" then error("anchor loop: a widget is anchored to itself, through others") end
    if rect then return rect end
    rects[widget] = "busy"

    if widget == UIParent then
        rect = { left = 0, bottom = 0, width = UIParent.width, height = UIParent.height }
        rects[widget] = rect
        return rect
    end

    local left, right, centerX, bottom, top, middle
    for _, anchor in ipairs(widget.points) do
        local point, relativeTo, relativePoint, x, y = unpack(anchor)
        local r = Rect(relativeTo or UIParent)
        local h, v = HORIZONTAL[relativePoint], VERTICAL[relativePoint]
        local ax = h == "left" and r.left or h == "right" and r.left + r.width or r.left + r.width / 2
        local ay = v == "low" and r.bottom or v == "high" and r.bottom + r.height or r.bottom + r.height / 2
        h, v = HORIZONTAL[point], VERTICAL[point]
        if h == "left" then left = ax + x elseif h == "right" then right = ax + x else centerX = ax + x end
        if v == "low" then bottom = ay + y elseif v == "high" then top = ay + y else middle = ay + y end
    end

    local width, height = widget.width, widget.height
    if widget.kind == "FontString" then
        local font = FontOf(widget)
        local size = font.fontSize or 12
        if not width or width == 0 then width = M.TextWidth(widget.text, font) end
        if not height or height == 0 then height = size + 2 end
    end
    rect = {}
    rect.left, rect.width, rect.holdX = Axis(left, right, centerX, width)
    rect.bottom, rect.height = Axis(bottom, top, middle, height)
    rects[widget] = rect
    return rect
end

----------------------------------------------------------------
-- Drawing
----------------------------------------------------------------
local function CSSColor(c)
    return string.format("rgba(%d,%d,%d,%.2f)", c[1] * 255, c[2] * 255, c[3] * 255, c[4] or 1)
end

local function Escape(text)
    return (tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- Text with WoW's color codes |cffRRGGBB...|r turned into HTML
local function TextHTML(text)
    local html = Escape(text)
    html = html:gsub("|c%x%x(%x%x%x%x%x%x)", '<span style="color:#%1">'):gsub("|r", "</span>")
    return html
end

local function FontFamily(path)
    path = (path or ""):upper()
    if path:find("ARIALN") then
        return "'Arial Narrow','Liberation Sans Narrow','Nimbus Sans Narrow','Roboto Condensed',sans-serif"
    end
    if path:find("FRIZQT") then return "'Friz Quadrata','Friz Quadrata TT',Georgia,serif" end
    return "sans-serif"
end

-- A class of the sheet of class icons, found by its coordinates
local function ClassOfCoords(coords)
    for class, c in pairs(CLASS_ICON_TCOORDS or {}) do
        if coords and math.abs(c[1] - coords[1]) < 0.001 and math.abs(c[3] - coords[3]) < 0.001 then
            return class
        end
    end
end

-- A fake icon: a colored square with two letters
local function IconHTML(box, letters, color, size)
    return string.format('<div style="%sbackground:%s;color:#111;font:bold %dpx sans-serif;' ..
        'display:flex;align-items:center;justify-content:center">%s</div>',
        box, color, math.max(6, math.floor(size * 0.5)), Escape(letters))
end

local function TextureHTML(texture, box, rect)
    if texture.color then
        return string.format('<div style="%sbackground:%s"></div>', box, CSSColor(texture.color))
    end
    local file = texture.file
    if file == nil then return "" end
    if type(file) == "string" and file:upper():find("WHITE8X8") then
        return string.format('<div style="%sbackground:#fff"></div>', box)
    end
    if type(file) == "string" and file:upper():find("UI%-CHARACTERCREATE%-CLASSES") then
        local class = ClassOfCoords(texture.texCoord)
        local color = class and RAID_CLASS_COLORS[class]
        if class and color then
            local css = CSSColor({ color.r, color.g, color.b, 1 })
            return IconHTML(box, class:sub(1, 1) .. class:sub(2, 2):lower(), css, rect.height)
        end
    end
    local fake = textures[file]
    if fake then return IconHTML(box, fake[1], fake[2], rect.height) end
    -- A texture the simulator doesn't know: a striped square, like a missing file
    return string.format('<div title="%s" style="%sbackground:repeating-linear-gradient(45deg,#f0f,#f0f 3px,#000 3px,#000 6px)"></div>',
        Escape(file), box)
end

local function FontStringHTML(text, rect, originLeft, originTop, containerWidth)
    if text.text == nil or text.text == "" then return "" end
    local font = FontOf(text)
    local own = text.textColor or font.textColor or { 1, 1, 1, 1 }
    local style = {
        "position:absolute", "white-space:nowrap",
        string.format("top:%.1fpx", originTop - (rect.bottom + rect.height)),
        string.format("height:%.1fpx", rect.height),
        string.format("line-height:%.1fpx", rect.height),
        string.format("font-size:%dpx", font.fontSize or 12),
        "font-family:" .. FontFamily(font.fontPath),
        "color:" .. CSSColor(own),
    }
    local shadow = text.shadowOffset or font.shadowOffset
    if shadow then
        local color = text.shadowColor or font.shadowColor or { 0, 0, 0, 1 }
        style[#style + 1] = string.format("text-shadow:%dpx %dpx 0 %s", shadow[1], -shadow[2], CSSColor(color))
    end
    if (font.fontFlags or ""):find("OUTLINE") then
        style[#style + 1] = "-webkit-text-stroke:0.6px #000;paint-order:stroke fill"
    end
    -- Held by one edge, a text is as wide as it is; held by both, it is justified and cut
    local left = rect.left - originLeft
    if rect.holdX == "both" or (text.width and text.width > 0) then
        style[#style + 1] = string.format("left:%.1fpx;width:%.1fpx", left, rect.width)
        style[#style + 1] = "text-align:" .. (text.justifyH or "CENTER"):lower()
        style[#style + 1] = "overflow:hidden;text-overflow:ellipsis"
    elseif rect.holdX == "high" then
        style[#style + 1] = string.format("right:%.1fpx", containerWidth - (left + rect.width))
    elseif rect.holdX == "middle" then
        style[#style + 1] = string.format("left:%.1fpx;transform:translateX(-50%%)", left + rect.width / 2)
    else
        style[#style + 1] = string.format("left:%.1fpx", left)
    end
    return string.format('<div style="%s">%s</div>', table.concat(style, ";"), TextHTML(text.text))
end

local LAYER_ORDER = { "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }   -- HIGHLIGHT: only under the mouse

-- Draws a widget and everything inside it, in the order WoW draws them
local function Draw(widget, out, originLeft, originTop, containerWidth)
    if not widget.shown then return end
    local rect = Rect(widget)
    local function Box(r)
        return string.format("position:absolute;left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;",
            r.left - originLeft, originTop - (r.bottom + r.height), r.width, r.height)
    end

    for _, layer in ipairs(LAYER_ORDER) do
        -- A status bar draws its fill in the ARTWORK layer, under the textures of that layer
        if layer == "ARTWORK" and widget.barFile and widget.max then
            local range = widget.max - widget.min
            local fill = range > 0 and math.max(0, math.min(1, (widget.value - widget.min) / range)) or 0
            local color = widget.barColor or { 1, 1, 1, 1 }
            local paint = CSSColor(color)
            local file = tostring(widget.barFile):upper()
            if file:find("UI%-STATUSBAR") then   -- the old texture: a shiny gradient
                paint = string.format("linear-gradient(%s,%s 45%%,rgba(0,0,0,.55) 100%%),%s",
                    "rgba(255,255,255,.45)", "rgba(255,255,255,0)", paint)
            end
            local box = Box({ left = rect.left, bottom = rect.bottom, width = rect.width * fill, height = rect.height })
            out[#out + 1] = string.format('<div style="%sbackground:%s"></div>', box, paint)
        end
        for _, region in ipairs(widget.regions) do
            if region.layer == layer and region.shown then
                local r = Rect(region)
                if region.kind == "Texture" then
                    out[#out + 1] = TextureHTML(region, Box(r), r)
                else
                    out[#out + 1] = FontStringHTML(region, r, originLeft, originTop, containerWidth)
                end
            end
        end
    end
    -- A button's text, centered
    if widget.kind == "Button" and widget.fontString then
        local font = FontOf(widget)
        local fake = { kind = "FontString", text = widget.fontString.text, fontObject = font, justifyH = "CENTER", width = rect.width }
        out[#out + 1] = FontStringHTML(fake, rect, originLeft, originTop, containerWidth)
    end
    for _, child in ipairs(widget.children) do
        Draw(child, out, originLeft, originTop, containerWidth)
    end
end

----------------------------------------------------------------
-- The page
----------------------------------------------------------------
local SCALE = 2   -- drawn twice as big as in game, to see the details
local PAD = 24    -- room around the window, for the icons that stick out

local function Write()
    local page = {
        "<!DOCTYPE html>",
        '<html lang="en"><head><meta charset="utf-8"><title>MiniMeter: sim render</title>',
        "<style>body{margin:0;padding:24px;background:#3a434c;font-family:sans-serif;color:#e8ecef}",
        "h1{font-size:20px;margin:0 0 4px}p{margin:0 0 20px;color:#c3cad1;font-size:13px}",
        ".shots{display:flex;flex-wrap:wrap;gap:28px}.shot h2{font-size:13px;font-weight:600;margin:0 0 8px}",
        ".stage{position:relative;overflow:hidden;background:#4d5862}",
        ".world{position:absolute;left:0;top:0;transform-origin:0 0}</style></head><body>",
        "<h1>MiniMeter: what the window looks like</h1>",
        "<p>Drawn by sim/sim.lua at x" .. SCALE .. ". Icons are stand-ins: the game shows the real spec, class and spell icons.</p>",
        '<div class="shots">',
    }
    for _, shot in ipairs(snapshots) do page[#page + 1] = shot end
    page[#page + 1] = "</div></body></html>"
    local file = assert(io.open(path, "w"))
    file:write(table.concat(page, "\n"))
    file:close()
end

-- The rectangle of a widget, for the checks: { left, bottom, width, height }
function M.Rect(widget)
    rects = {}
    return Rect(widget)
end

-- Draws the window as it is now, under a caption, and rewrites the page
function M.Snapshot(caption, window)
    rects = {}
    local rect = Rect(window)
    local originLeft = rect.left - PAD
    local originTop = rect.bottom + rect.height + PAD
    local width, height = rect.width + 2 * PAD, rect.height + 2 * PAD
    local out = {}
    if window.shown then
        Draw(window, out, originLeft, originTop, width)
    end
    snapshots[#snapshots + 1] = string.format(
        '<div class="shot"><h2>%s</h2><div class="stage" style="width:%dpx;height:%dpx">' ..
        '<div class="world" style="width:%dpx;height:%dpx;transform:scale(%d)">%s</div></div></div>',
        Escape(caption), width * SCALE, height * SCALE, width, height, SCALE, table.concat(out))
    Write()
end

return M
