# summarize-yt

YouTube video summaries organized by category and subcategory.

## Structure

```
<category>/[<subcategory>/]<video-id>/
  summary.md    — AI-generated summary
  transcript.md — Raw transcript
  metadata.md   — Video metadata (title, channel, date, duration)
```

## Setup

Add the `summarize-yt` function to your `~/.bashrc` (see the function source for the full implementation). A minimal alias to quickly open the summary collection:

```bash
alias syt='cd ~/summarize-yt'
```

## How it works

The `summarize-yt` bash function (in `~/.bashrc`):
1. Fetches the transcript via `yt-transcript.py` (through Tor)
2. Fetches metadata via `yt-dlp` (through Tor)
3. Auto-categorizes using Claude Haiku
4. Generates a summary using Claude Haiku
5. Updates `INDEX.md`

## Categories

- **ai-tools/** — AI models, agents, coding tools, business applications, concepts
- **finance/** — Investing, taxes, real estate
- **gaming/** — Game design, industry news
- **geopolitics/** — International relations
- **health/** — Nutrition, fitness, medical
- **netherlands/** — Dutch-specific content
- **online-business/** — Entrepreneurship, marketing, TikTok Shop
- **personal-growth/** — Mindset, productivity
- **political-philosophy/** — Political theory
- **religion-philosophy/** — Religion, philosophy
- **science/** — Physics, biology, technology
- **tech/** — Software, hardware, programming
- **concepts/** — Cross-domain conceptual content
- **culture/** — Society, media, trends

## Requirements

**OS:** Linux (Wayland or X11 desktop)

**Dependencies:**
- [Tor](https://www.torproject.org/) — running SOCKS5 proxy on `localhost:9050` for anonymous fetching
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — video metadata extraction
- [jq](https://jqlang.github.io/jq/) — JSON processing for metadata
- [glow](https://github.com/charmbracelet/glow) — terminal markdown rendering
- [Claude CLI](https://docs.anthropic.com/en/docs/claude-code) (`claude`) — auto-categorization and summarization (uses Haiku)
- `yt-transcript.py` — custom transcript fetcher (at `~/.local/bin/yt-transcript.py` with its own venv)
- Clipboard tool: `wl-paste` (Wayland) or `xclip`/`xsel` (X11) — for reading URLs from clipboard

## Backfill scripts

- `backfill-metadata.sh` — Fetches missing `metadata.md` files via yt-dlp/Tor
