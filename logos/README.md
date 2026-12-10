# logos

the outlines the pictures in `lua/wraith/statusline/logos.lua` were drawn from, each rendered in one colour at 46 by 46 and centred on 64 by 64, so the mark has a margin in its two cells. a picture keeps its shape as sixteen levels of transparency over a palette of one colour, which is what lets the line paint it for the theme.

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
rsvg-convert -w 46 -h 46 --stylesheet style.css claude.svg -o claude.png
magick claude.png -background none -gravity center -extent 64x64 claude.png
base64 -w0 claude.png
```
