-- the components a section can name. each takes the status the host gives every callback and returns the text
-- to draw, or nothing to stay out of the line, and a style of its own when the section's is not the right one.
local M = {}

local logos = require("wraith.statusline.logos")
local pictures = {}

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

-- logo is the provider's mark: a picture in two cells where the terminal shows pictures, a glyph elsewhere.
local function logo(status, options)
	if options.logos == false then
		return nil
	end
	local name, glyph = brand(status)
	if options.logos == "auto" and name and wraith.capabilities.images then
		if pictures[name] == nil then
			local made, picture = pcall(wraith.images.create, {
				data = logos[name],
				columns = 2,
				rows = 1,
			})
			-- a terminal that shows no pictures answers nil, and the glyph is drawn from then on.
			pictures[name] = made and picture or false
		end
		if pictures[name] then
			return pictures[name].text, pictures[name].foreground
		end
	end
	return options.glyphs[glyph], nil
end

function M.mode(status)
	return (tostring(status.mode or ""):gsub("%s+$", ""))
end

-- conversation names what is on screen: your own conversation, or the agent you went into.
function M.conversation(status)
	if status.agent and status.agent ~= "" then
		return "● " .. status.agent
	end
	return "⌂ main"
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
		nil,
		nil,
		{ level, { foreground = own[level] or options.thinking[level] or "accent", bold = true } }
end

-- provider is the provider's mark and the name of its profile.
function M.provider(status, _, options)
	local mark, foreground = logo(status, options)
	local name = status.connected == false and "offline" or status.provider or ""
	if not mark then
		return name
	end
	if foreground then
		-- a picture is told apart by its colour, so it is a piece of its own before the name.
		return mark, { foreground = foreground }, " " .. name
	end
	return mark .. " " .. name
end

function M.model(status)
	return status.model
end

function M.tokens(status)
	return short(status.tokens or 0)
end

-- context says how much of the context is taken and how much is left, in the warning colour when little is.
function M.context(status)
	local used, limit = status.tokens or 0, status.context or 0
	if limit <= 0 then
		return short(used)
	end
	local left = math.max(0, math.floor((1 - used / limit) * 100 + 0.5))
	local text = string.format("%s/%s · %d%% left", short(used), short(limit), left)
	if left <= 15 then
		return text, { foreground = "bg", background = "warn", bold = true }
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
