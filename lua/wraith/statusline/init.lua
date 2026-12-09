local M = {}

local components = require("wraith.statusline.components")

local defaults = {
	position = "footer",
	corner = { "title", "id" },
	sections = {
		a = { "mode" },
		b = { "conversation", "agents" },
		c = { "activity", "commands" },
		x = { "execution", "thinking" },
		y = { "provider", "model" },
		z = { "context" },
	},
	-- powerline: the arrows of a patched font. plain: bars any font has. or a table of the four marks.
	separators = "powerline",
	-- auto: the provider's mark as a picture where the terminal shows pictures, its glyph elsewhere.
	-- glyph: never a picture. false: no mark at all.
	logos = "auto",
	glyphs = { anthropic = "✻", openai = "⬡", ollama = "◉", other = "◇" },
	thinking = {
		off = "muted",
		auto = "second",
		minimal = "hint_refresh",
		low = "hint_refresh",
		medium = "accent",
		high = "hint_cancel",
		xhigh = "warn",
		max = "hint_quit",
		ultra = "variable",
	},
	-- a provider's own colours for its levels, by the name of its profile or its kind: { codex = { high = "warn" } }
	providers = {},
	-- a section's own colours over the ones the line works out: { b = { foreground = "fg", background = "#202020" } }
	styles = {},
	execution = { manual = "fg", blocks = "second", auto = "accent", dangerous = "hint_quit" },
	bar = "auto",
	-- the colour of the two outer sections in each mode; any other mode takes insert's.
	modes = { INSERT = "accent", NORMAL = "second", VISUAL = "warn", TERMINAL = "variable" },
}

local marks = {
	powerline = { left = "", right = "", inner_left = "", inner_right = "" },
	plain = { left = "", right = "", inner_left = "│", inner_right = "│" },
}

local options, region, corner
local cornerless = false
-- the sections dropped first when the line is wider than the screen.
local narrow = { "c", "x", "b", "y" }

-- runes counts the characters of a text: spans are placed by character.
local function runes(text)
	local _, count = text:gsub("[^\128-\191]", "")
	return count
end

-- cells counts the columns a text takes: a mark that sits on the character before it takes none.
local function cells(text)
	local _, above = text:gsub("\204[\128-\191]", "")
	local _, below = text:gsub("\205[\128-\175]", "")
	return runes(text) - above - below
end

-- mix blends two hex colours: how much of the second is laid over the first.
local function mix(under, over, share)
	local function parts(hex)
		local r, g, b = tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
		if not r then
			return nil
		end
		return tonumber(r, 16), tonumber(g, 16), tonumber(b, 16)
	end
	local r1, g1, b1 = parts(under)
	local r2, g2, b2 = parts(over)
	if not r1 or not r2 then
		return nil
	end
	local function blend(a, b)
		return math.floor(a + (b - a) * share + 0.5)
	end
	return string.format("#%02x%02x%02x", blend(r1, r2), blend(g1, g2), blend(b1, b2))
end

-- piece asks one component for its text and for a style of its own, if it has one.
local function piece(component, status)
	local name, given = component, {}
	if type(component) == "table" then
		name, given = component[1], component
	end
	local draw = name
	if type(name) == "string" then
		draw = components[name]
	end
	local drawn, text, style, rest, after = pcall(draw, status, given, options)
	if not drawn or type(text) ~= "string" or text == "" then
		return nil
	end
	return {
		text = (text:gsub("%c+", " ")),
		style = type(style) == "table" and style or nil,
		rest = type(rest) == "string" and rest or nil,
		after = type(after) == "table" and type(after[1]) == "string" and after or nil,
	}
end

-- frame builds the line and the spans that colour it for a screen of the given width.
local function frame(status)
	local sep = options.separators
	local tone = options.modes[(status.mode or ""):match("^%a+")] or options.modes.INSERT
	local palette = status.palette or {}
	local raised = mix(palette.bg, palette.fg, 0.16) or "border"
	local bar = options.bar == true or options.bar == "auto" and status.background ~= "inherit"
	local styles = {
		a = { foreground = "bg", background = tone, bold = true },
		b = { foreground = tone, background = raised, bold = true },
		c = { foreground = "fg", background = bar and mix(palette.bg, palette.fg, 0.07) or nil },
	}
	styles.z, styles.y, styles.x = styles.a, styles.b, styles.c
	for name, own in pairs(options.styles) do
		local style = {}
		for key, value in pairs(styles[name]) do
			style[key] = value
		end
		for key, value in pairs(own) do
			style[key] = value
		end
		styles[name] = style
	end

	local drawn = {}
	for name, components in pairs(options.sections) do
		drawn[name] = {}
		for _, component in ipairs(components) do
			drawn[name][#drawn[name] + 1] = piece(component, status)
		end
	end

	-- build lays out one side: its sections in order, each with a space either side and its pieces set apart.
	-- on the left an arrow follows a section and points into the next; on the right it leads and points back.
	local function build(names, inner, edge, leading)
		local parts, shown = {}, {}
		for _, name in ipairs(names) do
			if #drawn[name] > 0 then
				shown[#shown + 1] = name
			end
		end
		for index, name in ipairs(shown) do
			local base = styles[name]
			local section = { { " ", base } }
			for at, found in ipairs(drawn[name]) do
				if at > 1 then
					section[#section + 1] = { " " .. inner .. " ", base }
				end
				local function over(own)
					if not own then
						return base
					end
					local style = { background = base.background }
					for key, value in pairs(own) do
						style[key] = value
					end
					return style
				end
				section[#section + 1] = { found.text, over(found.style) }
				if found.rest then
					section[#section + 1] = { found.rest, base }
				end
				if found.after then
					section[#section + 1] = { found.after[1], over(found.after[2]) }
				end
			end
			section[#section + 1] = { " ", base }
			-- the arrow takes the colour of the section it belongs to, over the colour of the one beside it.
			local beside = shown[leading and index - 1 or index + 1]
			local arrow
			if edge ~= "" and base.background then
				arrow = { edge, { foreground = base.background, background = beside and styles[beside].background } }
			end
			if arrow and leading then
				parts[#parts + 1] = arrow
			end
			for _, part in ipairs(section) do
				parts[#parts + 1] = part
			end
			if arrow and not leading then
				parts[#parts + 1] = arrow
			end
		end
		return parts
	end

	local function width(parts)
		local total = 0
		for _, part in ipairs(parts) do
			total = total + cells(part[1])
		end
		return total
	end

	local left, right
	local screen = math.max(20, tonumber(status.width) or 80)
	local dropping = 1
	while true do
		left = build({ "a", "b", "c" }, sep.inner_left, sep.left, false)
		right = build({ "x", "y", "z" }, sep.inner_right, sep.right, true)
		if width(left) + width(right) + 1 <= screen then
			break
		end
		-- too wide: the middle sections give way first, one piece at a time, then the rest.
		local dropped = false
		while dropping <= #narrow and not dropped do
			local pieces = drawn[narrow[dropping]]
			if #pieces > 0 then
				table.remove(pieces)
				dropped = true
			else
				dropping = dropping + 1
			end
		end
		if not dropped then
			break
		end
	end

	local line, spans, column = "", {}, 0
	local function add(part)
		local count = runes(part[1])
		if part[2] and count > 0 then
			spans[#spans + 1] = {
				start = { line = 0, column = column },
				["end"] = { line = 0, column = column + count },
				style = part[2],
			}
		end
		line, column = line .. part[1], column + count
	end
	for _, part in ipairs(left) do
		add(part)
	end
	add({ string.rep(" ", math.max(1, screen - width(left) - width(right))), styles.c })
	for _, part in ipairs(right) do
		add(part)
	end
	return { line }, spans
end

-- cornered builds the rows at the right of the header: the first in plain text, the second fainter.
local function cornered(status)
	local lines, spans = {}, {}
	for row, component in ipairs(options.corner) do
		local found = piece(component, status)
		local text = ""
		if found then
			local base = { foreground = row == 1 and "fg" or "muted" }
			local column = 0
			local function add(part, own)
				local style = base
				if own then
					style = {}
					for key, value in pairs(own) do
						style[key] = value
					end
				end
				local count = runes(part)
				if count > 0 then
					spans[#spans + 1] = {
						start = { line = row - 1, column = column },
						["end"] = { line = row - 1, column = column + count },
						style = style,
					}
				end
				text, column = text .. part, column + count
			end
			add(found.text, found.style)
			if found.rest then
				add(found.rest)
			end
			if found.after then
				add(found.after[1], found.after[2])
			end
		end
		lines[row] = text
	end
	return lines, spans
end

-- draw puts the line on screen from what the host says the workspace is doing.
local function draw(ctx)
	local status = ctx and ctx.status
	if not status then
		return
	end
	if options.position == "footer" and #options.corner > 0 and not cornerless then
		local lines, spans = cornered(status)
		if corner and not pcall(wraith.regions.set, corner, { lines = lines, spans = spans }) then
			pcall(wraith.regions.delete, corner)
			corner = nil
		end
		if not corner then
			local made, id = pcall(wraith.regions.create, { slot = "status", lines = lines, spans = spans })
			corner = made and id or nil
			cornerless = not made and tostring(id):find("region slot", 1, true) ~= nil
		end
	end
	local lines, spans = frame(status)
	-- a region the host took back, as a reload does, is drawn anew.
	if region and not pcall(wraith.regions.set, region, { lines = lines, spans = spans }) then
		region = nil
	end
	if not region then
		region = wraith.regions.create({ slot = options.position, lines = lines, spans = spans })
	end
end

-- configure checks what the user gave against what the line knows, so a mistyped name says so.
local function configure(given)
	local set = {}
	for name, value in pairs(defaults) do
		set[name] = value
	end
	assert(given == nil or type(given) == "table", "statusline options must be a table")
	for name, value in pairs(given or {}) do
		assert(defaults[name] ~= nil, "unknown statusline option: " .. tostring(name))
		set[name] = value
	end
	assert(set.position == "footer" or set.position == "header", "statusline position is footer or header")
	assert(
		set.logos == "auto" or set.logos == "glyph" or set.logos == false,
		'statusline logos is "auto", "glyph" or false'
	)
	if type(set.separators) == "string" then
		assert(marks[set.separators], 'statusline separators is "powerline", "plain" or a table')
		set.separators = marks[set.separators]
	end
	assert(type(set.separators) == "table", 'statusline separators is "powerline", "plain" or a table')
	local separators = {}
	for name, mark in pairs(marks.plain) do
		local value = set.separators[name]
		assert(
			value == nil or type(value) == "string" and #value <= 16,
			"statusline separator " .. name .. " is a short text"
		)
		separators[name] = value or mark
	end
	set.separators = separators
	assert(type(set.sections) == "table", "statusline sections must be a table")
	local sections = {}
	for name in pairs(defaults.sections) do
		sections[name] = {}
	end
	local known = components
	for name, components in pairs(set.sections) do
		assert(sections[name], "unknown statusline section: " .. tostring(name))
		assert(type(components) == "table", "statusline section " .. name .. " is a list of components")
		for _, component in ipairs(components) do
			local kind = type(component) == "table" and component[1] or component
			assert(
				type(kind) == "function" or type(kind) == "string" and known[kind],
				"unknown statusline component: " .. tostring(kind)
			)
		end
		sections[name] = components
	end
	-- a section the user did not name keeps what it shows by default.
	for name, components in pairs(defaults.sections) do
		if set.sections[name] == nil then
			sections[name] = components
		end
	end
	set.sections = sections
	if set.corner == false then
		set.corner = {}
	end
	assert(type(set.corner) == "table" and #set.corner <= 2, "statusline corner is false or one or two components")
	for _, component in ipairs(set.corner) do
		local kind = type(component) == "table" and component[1] or component
		assert(
			type(kind) == "function" or type(kind) == "string" and known[kind],
			"unknown statusline component: " .. tostring(kind)
		)
	end
	assert(set.bar == "auto" or set.bar == true or set.bar == false, 'statusline bar is "auto", true or false')
	for _, name in ipairs({ "glyphs", "modes", "thinking", "execution" }) do
		assert(type(set[name]) == "table", "statusline " .. name .. " must be a table")
		local merged = {}
		for key, value in pairs(defaults[name]) do
			merged[key] = value
		end
		for key, value in pairs(set[name]) do
			assert(
				type(value) == "string" and #value <= 32,
				"statusline " .. name .. "." .. tostring(key) .. " is a short text"
			)
			merged[key] = value
		end
		set[name] = merged
	end
	assert(type(set.providers) == "table", "statusline providers must be a table")
	for provider, levels in pairs(set.providers) do
		assert(type(levels) == "table", "statusline providers." .. tostring(provider) .. " is a table of levels")
		for level, colour in pairs(levels) do
			assert(
				type(colour) == "string" and #colour <= 32,
				"statusline providers." .. tostring(provider) .. "." .. tostring(level) .. " is a short text"
			)
		end
	end
	assert(type(set.styles) == "table", "statusline styles must be a table")
	for name, style in pairs(set.styles) do
		assert(defaults.sections[name], "unknown statusline section: " .. tostring(name))
		assert(type(style) == "table", "statusline styles." .. name .. " is a table")
		for key, value in pairs(style) do
			assert(
				(key == "foreground" or key == "background") and type(value) == "string" and #value <= 32
					or key == "bold" and type(value) == "boolean",
				"statusline styles." .. name .. " takes foreground, background and bold"
			)
		end
	end
	return set
end

-- setup draws the line and keeps it current: the host says when what it shows has changed.
function M.setup(given)
	assert(
		wraith.capabilities.status and wraith.capabilities.regions,
		"statusline needs a wraith that offers the status and regions"
	)
	options = configure(given)
	for _, event in ipairs({ "ready", "session_changed", "status_changed" }) do
		wraith.events.on(event, draw)
	end
end

-- frame is what the line would be for a status: what a test or another extension reads.
M.frame = function(status, given)
	options = configure(given)
	return frame(status)
end

return M
