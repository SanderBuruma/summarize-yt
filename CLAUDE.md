# summarize-yt

YouTube video summaries organized by category and subcategory.

## Structure

```
<category>/[<subcategory>/]<video-id>/
  summary.md    — AI-generated summary
  transcript.md — Raw transcript
```

## Categories with subcategories

Categories that exceed ~30 entries should be split into subcategories:

### ai-tools/
- `claude-code` — Claude Code features, skills, workflows, tutorials
- `models` — Model reviews, benchmarks, comparisons (Qwen, Kimi, etc.)
- `agents` — Non-Claude coding agents, automation tools, dev platforms
- `concepts` — Fundamentals, techniques, RAG, prompt engineering, AI ethics/society
- `business` — Using AI for business, solopreneur with AI, AI marketing

### online-business/
- `tiktok-shop` — TikTok Shop affiliate marketing, AI video creation for TikTok
- `entrepreneurship` — Business strategy, growth phases, cash flow, scaling
- `marketing` — Branding, influencer marketing, LinkedIn, viral content

## When adding new summaries

1. Pick the best-fitting category. If a category has subcategories, pick the subcategory.
2. If no subcategory fits, place directly in the category root — it will be sorted in a future reorganization.
3. After adding, update `INDEX.md` with the new entry.
4. When a category without subcategories grows past ~30 entries, propose subcategories.
5. Keep this CLAUDE.md up to date — when subcategories are added, renamed, or their scope shifts, update the descriptions here so future sessions have accurate guidance.
