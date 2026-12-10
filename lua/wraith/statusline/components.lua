-- the components a section can name. each takes the status the host gives every callback and returns the text
-- to draw, or nothing to stay out of the line, and a style of its own when the section's is not the right one.
local M = {}

local logos = require("wraith.statusline.logos")
local tint = require("wraith.statusline.tint")
local tones = require("wraith.statusline.tones")
local pictures, shades = {}, {}

-- short writes a count of tokens the way a person reads it: 950, 2.7k, 128k, 1.2m.
local function short(count)
	if count < 1000 then
		return tostring(count)
	end
	if count < 100000 then
		return (string.format("%.1fk", count / 1000):gsub("%.0k$", "k"))
	end
	if count < 1000000 then
		return string.format("%dk", math.floor(count / 1000 + 0.5))
	end
	return (string.format("%.1fm", count / 1000000):gsub("%.0m$", "m"))
end

-- brand names whose mark a provider is drawn with, from its kind and then from the model it runs.
local function brand(status)
	local kind, model = status.provider_kind or "", (status.model or ""):lower()
	if kind == "claude-cli" or model:find("claude", 1, true) then
		return "claude", "anthropic"
	end
	if kind == "anthropic" then
		return "anthropic", "anthropic"
	end
	if
		kind == "codex-cli"
		or kind == "openai" and (model:find("^gpt") or model:find("^o%d") or model:find("codex", 1, true))
	then
		return "openai", "openai"
	end
	if kind == "ollama" then
		return "ollama", "ollama"
	end
	return nil, "other"
end

-- coloured is the one colour a logo is painted in, or nil to leave it as drawn: its own hue at the strength of
-- the theme by default, so a brand's colour is no louder than the theme's own.
local function coloured(name, status, options)
	if options.logo_colour == "brand" then
		return nil
	end
	if options.logo_colour ~= "theme" then
		return tones.hex(options.logo_colour, status.palette)
	end
	if shades[name] == nil then
		shades[name] = tint.shade(logos[name]) or false
	end
	return shades[name] and tones.tuned(shades[name], status.palette) or nil
end

-- logo is the provider's mark: a picture in two cells where the terminal shows pictures, a glyph elsewhere.
-- a picture that could not be painted is drawn in its own colours.
-- a terminal that shows no pictures answers nil, and the glyph is drawn from then on.
local function logo(status, options)
	if options.logos == false then
		return nil
	end
	local name, glyph = brand(status)
	if options.logos == "auto" and name and wraith.capabilities.images then
		local colour = coloured(name, status, options)
		local key = name .. (colour or "")
		if pictures[key] == nil then
			local data = colour and tint.paint(logos[name], colour) or logos[name]
			local made, picture = pcall(wraith.images.create, { data = data, columns = 2, rows = 1 })
			if not made and colour then
				made, picture = pcall(wraith.images.create, { data = logos[name], columns = 2, rows = 1 })
			end
			pictures[key] = made and picture or false
		end
		if pictures[key] then
			return pictures[key].text, pictures[key].foreground
		end
	end
	return options.glyphs[glyph], nil
end

function M.mode(status)
	return (tostring(status.mode or ""):gsub("%s+$", ""))
end

-- cut keeps a name inside the width given, with a mark where the rest was.
local function cut(name, width)
	local kept, count = {}, 0
	for letter in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		count = count + 1
		if count <= width then
			kept[count] = letter
		end
	end
	if count > width then
		return table.concat(kept, "", 1, width - 1) .. "…"
	end
	return name
end

-- branch is the git branch of the working directory behind git's mark, cut where it is longer than the width
-- given, 24 by default. a directory with no branch to name says so, as an editor does for a buffer with no file.
function M.branch(status, given, options)
	local name = status.branch
	if type(name) ~= "string" or name == "" then
		name = "[No Name]"
	end
	return options.glyphs.branch .. " " .. cut(name, math.max(4, tonumber(given and given.width) or 24))
end

-- conversation names the agent you went into, and nothing while your own conversation is on screen.
function M.conversation(status)
	if status.agent and status.agent ~= "" then
		return "● " .. status.agent
	end
	return nil
end

-- agents counts the agents of your conversation: those at work of all there are, and those that ask you.
function M.agents(status)
	local all = #(status.agents or {})
	if all == 0 then
		return nil
	end
	local text = string.format("agents %d/%d", status.agents_working or 0, all)
	if (status.agents_asking or 0) > 0 then
		return text .. " ◆" .. status.agents_asking, { foreground = "warn", bold = true }
	end
	return text
end

-- commands counts the commands that still run, and says how many of them the assistant waits for.
function M.commands(status)
	local running = status.commands_running or 0
	if running == 0 then
		return nil
	end
	local text = "$ " .. running .. " running"
	if (status.commands_waited or 0) > 0 then
		text = text .. " · " .. status.commands_waited .. " waited"
	end
	return text
end

-- activity says what the reply on screen is doing, and how many prompts wait behind it.
function M.activity(status)
	local text = status.busy and status.phase ~= "" and status.phase or nil
	if (status.queued or 0) > 0 then
		text = (text and text .. " · " or "") .. status.queued .. " queued"
	end
	return text, { foreground = "accent" }
end

-- execution is the execution mode, in the colour of the mode.
function M.execution(status, _, options)
	local mode = status.execution_mode
	if not mode or mode == "" then
		return nil
	end
	return mode:upper(), { foreground = options.execution[mode] or "fg", bold = true }
end

-- thinking is the thinking level, the word in plain text and the level in the colour of the level: the provider's
-- own where it has one, a level no colour is named for in the accent.
function M.thinking(status, _, options)
	local level = status.thinking
	if not level or level == "" then
		return nil
	end
	local own = options.providers[status.provider] or options.providers[status.provider_kind] or {}
	return "think ",
		{ foreground = "muted" },
		nil,
		{ level, { foreground = own[level] or options.thinking[level] or "accent", bold = true } }
end

-- provider is the provider's mark and the name of its profile.
-- a picture is told apart by its colour, so it is a piece of its own before the name.
function M.provider(status, _, options)
	local mark, foreground = logo(status, options)
	local name = status.connected == false and "offline" or status.provider or ""
	if not mark then
		return name
	end
	if foreground then
		return mark, { foreground = foreground }, " " .. name
	end
	return mark .. " " .. name
end

-- brief is the part of a model's id that tells it apart: no publisher or path before it, and no file format,
-- quantisation, date or "latest" after it. a tag that says a size, as in qwen3-coder:30b, stays.
local function brief(id)
	local name = id:match("([^/]+)$") or id
	local base, tag = name:match("^(.-):([^:]*)$")
	if base and base ~= "" then
		local said = tag ~= "" and tag ~= "latest" and not tag:match("^[iI]?[qQ]%d") and not tag:match("^[fF][pP]?%d+$")
		name = said and base .. ":" .. tag or base
	end
	name = name:gsub("[%-_.][gG][gG][uU][fF]$", "")
	name = name:gsub("[%-_][iI]?[qQ]%d[%w_]*$", "")
	name = name:gsub("[%-_][fF][pP]?%d+$", "")
	name = name:gsub("[%-@]%d%d%d%d%d%d%d%d$", "")
	return name
end

-- model is the model's name in brief, cut where it is longer than the width given, 24 by default.
-- { "model", width = 32 } gives it more room and { "model", full = true } the whole id.
function M.model(status, given)
	local name = status.model
	if type(name) ~= "string" or name == "" then
		return nil
	end
	if not (given and given.full) then
		name = brief(name)
	end
	return cut(name, math.max(4, tonumber(given and given.width) or 24))
end

function M.tokens(status)
	return short(status.tokens or 0)
end

-- context says how much of the context is taken and how much is left: on the warning colour when little is,
-- on red when next to none is.
function M.context(status)
	local used, limit = status.tokens or 0, status.context or 0
	if limit <= 0 then
		return short(used)
	end
	local left = math.max(0, math.floor((1 - used / limit) * 100 + 0.5))
	local text = string.format("%s/%s · %d%% left", short(used), short(limit), left)
	if left <= 15 then
		return text, { foreground = "bg", background = left <= 5 and "red" or "warn", bold = true }
	end
	return text
end

-- title is the title of the conversation on screen.
function M.title(status)
	return status.title ~= "" and status.title or nil
end

-- id is the short id of the conversation on screen, as wraith writes it beside the title.
function M.id(status)
	local id = status.session or status.conversation
	if type(id) ~= "string" or id == "" then
		return nil
	end
	return id:sub(1, 8)
end

return M
