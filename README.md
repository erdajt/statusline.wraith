# statusline

a status line for wraith in the manner of lualine: the last row of the screen says what the workspace is doing, in six sections you fill with components.

```
 INSERT  ⌂ main │ agents 1/2  thinking · 1 queued          AUTO │ think high  ✻ claude │ fable-5  2.7k/200k · 99% left
```

that is the line with `separators = "plain"`. by default each section ends in an arrow of a patched font, as lualine's do.

it ships with wraith and loads through Shroud. it is drawn from the status wraith gives every extension and redrawn when that status changes, so it costs nothing while nothing changes.

## what it shows

| section | by default | |
| --- | --- | --- |
| `a` | `mode` | the editing mode, in the colour of the mode |
| `b` | `branch`, `conversation`, `agents` | the git branch of the working directory; the agent you went into; agents at work of all there are, and those that ask you |
| `c` | `activity`, `commands` | what the reply is doing and how many prompts wait; commands that still run |
| `x` | `execution`, `thinking` | manual, blocks, auto or dangerous, in the colour of the mode; the thinking level, in the colour of the level |
| `y` | `provider`, `model` | the provider's logo and profile; the model, by the part of its id that tells it apart |
| `z` | `context` | tokens taken of the context, and how much is left |

`a`, `b`, `c` fill from the left and `x`, `y`, `z` from the right. on a screen too narrow for all of it the middle gives way first: `c`, then `x`, `b` and `y`, one component at a time, and the mode and the context stay.

the other components are `tokens`, the count alone, `title`, the conversation's title, and `id`, its short id.

`model` leaves out what does not tell a model apart: the publisher or path before its name, and a file format, quantisation, date or `latest` after it, so `hf.co/someone/Qwen3.5-9B-heretic-v2-GGUF:Q5_K_M` reads `Qwen3.5-9B-heretic-v2` and `qwen3-coder:30b` stays as it is. a name still longer than 24 characters is cut. `{ "model", width = 32 }` gives it more room and `{ "model", full = true }` shows the whole id.

`branch` is the branch the working directory's repository is on, behind git's mark as a patched font draws it. a commit checked out on its own shows by its first seven characters, and a directory with no repository reads `[No Name]`. a name longer than 24 characters is cut, and `{ "branch", width = 40 }` gives it more room. `glyphs = { branch = "⎇" }` draws the mark with a character any font has.

## the header

what the line says, wraith's header no longer says: the editing mode and the focus, the thinking level, the execution mode and the context leave its two rows, and the conversation's title and id stand at their right instead of under the prompt. the name, the provider and the model stay.

```lua
corner = { "title", "id" }, -- a component a row, two at most; your own function is one too
corner = false, -- the header as wraith draws it
```

with `corner = false` the title is not on screen unless a section names `title`. the corner is drawn only with the line in the footer: in the header the line takes the top row, and the title stays where wraith draws it.

## colours

every colour of the line is the theme's or is worked out from it, so the line changes with the theme and is never louder than it.

the two outer sections are the theme's background colour on the colour of the mode. the two beside them are the colour of the mode on the theme's border colour. the middle is plain text, and the marks between the pieces of a section are fainter than the pieces. where the theme draws its own background the middle is a bar across the row, in a shade between the background and the border; where you keep the terminal's background (`appearance.background: inherit`) the middle keeps it too. `bar = true` or `bar = false` says so either way.

a theme names an accent, a second colour and a warning colour, and the line needs a few more: a red for `dangerous`, a blue for a low thinking level. `red`, `orange`, `yellow`, `green`, `cyan`, `blue` and `purple` are those hues as light and as colourful as the theme's own three, measured the way the eye sees them. in a soft theme they are soft, in a vivid one vivid, in a light one dark enough to read, and in a theme of greys they are greys.

each thinking level has a colour, whichever provider names it: `off` muted, `auto` the second colour, `minimal` and `low` blue, `medium` the accent, `high` yellow, `xhigh` the warning colour, `max` red, `ultra` green; a level with no colour named takes the accent. `thinking` and `execution` change them by name, and `providers` gives one provider its own, by the name of its profile or by its kind: `providers = { codex = { high = "warn" } }`.

the context is on the warning colour when 15% or less is left, and on red at 5%.

`styles` gives a section its own colours over the ones worked out above, for any of `a`, `b`, `c`, `x`, `y`, `z`: `styles = { b = { foreground = "fg", background = "#202020" }, c = { bold = true } }`. a colour is a name of the theme, one of the hues above or a `#rrggbb` value.

the line is one row, and wraith has two places for one: `position = "footer"`, the last row, and `position = "header"`, the first.

## logos

the provider's mark is drawn as a picture, two cells wide with a margin around it, in a terminal that draws pictures: kitty and ghostty. anywhere else it is a glyph. claude and anthropic, openai and codex, and ollama have a mark; any other provider gets `◇`.

```lua
logos = "auto", -- a picture where the terminal draws pictures, a glyph elsewhere
logos = "glyph", -- never a picture
logos = false, -- no mark
```

a picture is painted in its brand's hue at the strength of the theme, so the mark is as loud as the theme and no louder:

```lua
logo_colour = "theme", -- the brand's hue, as light and as colourful as the theme
logo_colour = "brand", -- the brand's own colours
logo_colour = "fg", -- one colour: a name of the theme, a hue or #rrggbb
```

`glyphs` sets the glyph for `anthropic`, `openai`, `ollama` and `other`, and git's mark for `branch`. `WRAITH_IMAGES=0` in the environment keeps pictures off in every extension. where the outlines are from is in [logos](logos/README.md).

## configuration

```lua
require("shroud").setup({
	{
		"erdajt/statusline.wraith",
		opts = {
			position = "footer", -- the last row of the screen; "header" is the top row, in place of wraith's own
			separators = "powerline", -- the arrows of a patched font; "plain" for bars any font has
			logos = "auto",
			logo_colour = "theme", -- the brand's hue at the strength of the theme; "brand" for its own colours
			corner = { "title", "id" }, -- at the right of wraith's header, in place of what the line says
			sections = {
				a = { "mode" },
				b = { "branch", "conversation", "agents" },
				c = { "activity", "commands" },
				x = { "execution", "thinking" },
				y = { "provider", "model" },
				z = { "context" },
			},
			-- the colour of the two outer sections in each mode
			modes = { INSERT = "accent", NORMAL = "second", VISUAL = "warn", TERMINAL = "green" },
			glyphs = { anthropic = "✻", openai = "⬡", ollama = "◉", other = "◇", branch = "" },
			-- the colour of each thinking level and each execution mode
			thinking = { off = "muted", auto = "second", low = "blue", medium = "accent", high = "yellow", xhigh = "warn", max = "red", ultra = "green" },
			providers = {}, -- a provider's own colours for its levels: { codex = { high = "warn" } }
			styles = {}, -- a section's own colours: { b = { foreground = "fg", background = "#202020" } }
			execution = { manual = "fg", blocks = "second", auto = "accent", dangerous = "red" },
			bar = "auto", -- a bar across the row where the theme draws its background
		},
	},
})
```

a section you do not name keeps its default, and `{}` empties one. `separators` also takes a table of the four marks: `left` and `right` between sections, `inner_left` and `inner_right` between the components of one. colours are the names of the theme, `accent`, `second`, `warn`, `muted`, `fg`, `bg`, `border`, the hues the line works out from it, `red`, `orange`, `yellow`, `green`, `cyan`, `blue`, `purple`, or a hex colour. `variable`, `hint_quit`, `hint_refresh` and `hint_cancel` are wraith's own fixed colours and do not change with the theme.

a component can be your own function. it gets the status and returns the text, or nothing to stay out of the line, and a style when the section's is not the right one:

```lua
sections = {
	c = {
		"activity",
		function(status)
			if status.agents_asking > 0 then
				return status.agents_asking .. " waiting for you", { foreground = "warn", bold = true }
			end
		end,
	},
}
```

`status` is [`ctx.status`](https://github.com/erdajt/wraith/blob/main/docs/lua/workspace.md#the-status): `mode`, `focus`, `provider`, `provider_kind`, `model`, `thinking`, `execution_mode`, `connected`, `tokens`, `context`, `busy`, `phase`, `queued`, `agents`, `agents_working`, `agents_asking`, `agent`, `commands_running`, `commands_waited`, `title`, `width`.

with wraith's `tips` setting on, the row of keys is in the row above the line.

to leave the line out:

```lua
require("shroud").setup({
	{ "erdajt/statusline.wraith", enabled = false },
})
```

an unknown option, section or component stops the package from loading, with a message that names it.

## requirements

a wraith that offers `wraith.capabilities.status` and `regions`. pictures need `wraith.capabilities.images`. the corner needs a wraith with the `status` region slot; on an older one the header stays as it is.

## tests

wraith's integration tests drive the pinned commit of this package through the host: the line in each mode, with agents and on a narrow screen, its colours in two themes, the logo as a picture painted for the theme, and sections and components of the user's own.

## license

gpl-3.0, as [LICENSE](LICENSE) says.
