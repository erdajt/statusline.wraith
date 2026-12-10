-- the colours the line works out from the theme: a hue the theme has no colour for, a brand's own hue, and
-- blends, each as strong and as bright as the theme's own accent colours, so none stands out of the theme.
local M = {}

local hues = { red = 22, orange = 55, yellow = 92, green = 148, cyan = 200, blue = 255, purple = 305 }
local named = {
	red = "hint_quit",
	orange = "warn",
	yellow = "hint_cancel",
	green = "variable",
	cyan = "hint_refresh",
	blue = "hint_refresh",
	purple = "accent",
}

local function parts(hex)
	local r, g, b = tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
	if not r then
		return nil
	end
	return tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
end

local function hex(r, g, b)
	local function byte(value)
		return math.floor(math.max(0, math.min(1, value)) * 255 + 0.5)
	end
	return string.format("#%02x%02x%02x", byte(r), byte(g), byte(b))
end

-- seen turns a colour into how light, how colourful and of what hue the eye takes it to be (oklch): two
-- colours that agree in the first two look equally strong, which equal saturation does not give.
local function seen(r, g, b)
	local function linear(value)
		if value <= 0.04045 then
			return value / 12.92
		end
		return ((value + 0.055) / 1.055) ^ 2.4
	end
	r, g, b = linear(r), linear(g), linear(b)
	local l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ^ (1 / 3)
	local m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ^ (1 / 3)
	local s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ^ (1 / 3)
	local green = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
	local blue = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	return 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		math.sqrt(green * green + blue * blue),
		math.deg(math.atan2(blue, green)) % 360
end

-- shown is the colour of a lightness, colourfulness and hue, or nil when no screen can show it.
local function shown(light, colourful, hue)
	local green, blue = colourful * math.cos(math.rad(hue)), colourful * math.sin(math.rad(hue))
	local l = (light + 0.3963377774 * green + 0.2158037573 * blue) ^ 3
	local m = (light - 0.1055613458 * green - 0.0638541728 * blue) ^ 3
	local s = (light - 0.0894841775 * green - 1.2914855480 * blue) ^ 3
	local function screen(value)
		if value < -0.0005 or value > 1.0005 then
			return nil
		end
		value = math.max(0, math.min(1, value))
		if value <= 0.0031308 then
			return value * 12.92
		end
		return 1.055 * value ^ (1 / 2.4) - 0.055
	end
	local r = screen(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)
	local g = screen(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)
	local b = screen(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
	if not (r and g and b) then
		return nil
	end
	return hex(r, g, b)
end

-- strength reads how light and how colourful the theme's accent colours are. a theme of greys has no colour
-- to give, and every hue worked out from it is a grey too.
local function strength(palette)
	local light, count, colourful, coloured = 0, 0, 0, 0
	for _, name in ipairs({ "accent", "second", "warn" }) do
		local r, g, b = parts(palette[name])
		if r then
			local l, c = seen(r, g, b)
			light, count = light + l, count + 1
			if c > 0.02 then
				colourful, coloured = colourful + c, coloured + 1
			end
		end
	end
	if count == 0 then
		return nil
	end
	return light / count, coloured > 0 and colourful / coloured or 0
end

-- at is a hue as light and as colourful as asked, and less colourful where a screen cannot show that much.
local function at(light, colourful, hue)
	for _ = 1, 40 do
		local found = shown(light, colourful, hue)
		if found then
			return found
		end
		colourful = colourful * 0.92
	end
	return shown(light, 0, hue)
end

-- mix lays a share of one colour over another.
function M.mix(under, over, share)
	local r1, g1, b1 = parts(under)
	local r2, g2, b2 = parts(over)
	if not r1 or not r2 then
		return nil
	end
	return hex(r1 + (r2 - r1) * share, g1 + (g2 - g1) * share, b1 + (b2 - b1) * share)
end

-- colour turns a name into what the host draws: a hue becomes the theme's shade of it, anything else is the
-- host's to read. a wraith that does not say its palette is asked for the nearest colour it has a name for.
function M.colour(name, palette)
	local hue = hues[name]
	if not hue then
		return name
	end
	local light, colourful = strength(palette or {})
	if not light then
		return named[name]
	end
	return at(light, colourful, hue)
end

-- hex is a colour as #rrggbb where the line can work it out, for blending.
function M.hex(name, palette)
	local found = M.colour(name, palette)
	if parts(found) then
		return found
	end
	return parts((palette or {})[found]) and palette[found] or nil
end

-- tuned keeps the hue of a colour from outside the theme and takes the theme's strength: a grey stays grey.
function M.tuned(colour, palette)
	local r, g, b = parts(colour)
	local light, colourful = strength(palette or {})
	if not r or not light then
		return nil
	end
	local _, own, hue = seen(r, g, b)
	return at(light, own > 0.04 and colourful or math.min(own, colourful), hue)
end

return M
