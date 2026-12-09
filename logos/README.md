# logos

the outlines the pictures in `lua/wraith/statusline/logos.lua` were drawn from, each rendered at 64 by 64 in one colour.

| file | mark | from |
| --- | --- | --- |
| `claude.svg` | claude | simple icons 15 |
| `anthropic.svg` | anthropic | simple icons 15 |
| `ollama.svg` | ollama | simple icons 15 |
| `openai.svg` | openai | simple icons 11 |

simple icons publishes its files under cc0. the marks themselves are trademarks of their owners and are used here only to name the provider a conversation runs on. `logos = "glyph"` or `logos = false` draws the line without them.

to draw one again:

```sh
printf 'path{fill:#D97757}' > style.css
rsvg-convert -w 64 -h 64 --stylesheet style.css claude.svg -o claude.png
base64 -w0 claude.png
```
