# summarize-yt bash functions
# Source this file from ~/.bashrc:
#   source ~/summarize-yt/summarize-yt.bashrc

_yt-video-id() {
  local url="$1"
  if [[ "$url" == *"youtu.be/"* ]]; then
    local id="${url##*youtu.be/}" && echo "${id%%[?&#]*}"
  elif [[ "$url" == *"v="* ]]; then
    local id="${url##*v=}" && echo "${id%%[&#]*}"
  else
    echo "$url"
  fi
}

_yt-format-metadata() {
  local json="$1"
  local title channel upload_date duration views likes url desc tags
  title=$(echo "$json" | jq -r '.title // "N/A"')
  channel=$(echo "$json" | jq -r '.channel // .uploader // "N/A"')
  upload_date=$(echo "$json" | jq -r '.upload_date // "N/A"')
  duration=$(echo "$json" | jq -r 'if .duration then (.duration | tostring + "s (" + (. / 60 | floor | tostring) + "m " + (. % 60 | tostring) + "s)") else "N/A" end')
  views=$(echo "$json" | jq -r '.view_count // "N/A"')
  likes=$(echo "$json" | jq -r '.like_count // "N/A"')
  url=$(echo "$json" | jq -r '.webpage_url // .original_url // "N/A"')
  desc=$(echo "$json" | jq -r '.description // "N/A"')
  tags=$(echo "$json" | jq -r '.tags // [] | join(", ")')
  cat <<EOF
# Video Metadata

- **Title:** $title
- **Channel:** $channel
- **Upload Date:** $upload_date
- **Duration:** $duration
- **Views:** $views
- **Likes:** $likes
- **URL:** $url

## Description

$desc
EOF
  if [[ -n "$tags" ]]; then
    cat <<EOF

## Tags

$tags
EOF
  fi
}

_yt-update-index() {
  local index="$1" category="$2" video_id="$3" about="$4"
  local row="| [${category}/${video_id}/summary.md](${category}/${video_id}/summary.md) | ${about} |"
  if grep -q "| \[${category}/" "$index" 2>/dev/null; then
    local last_line
    last_line=$(grep -n "| \[${category}/" "$index" | tail -1 | cut -d: -f1)
    sed -i "${last_line}a\\${row}" "$index"
  else
    local header
    header=$(echo "$category" | sed 's/-/ /g; s/\b\(.\)/\u\1/g')
    printf '\n---\n\n## %s\n\n| File | About |\n|------|-------|\n%s\n' "$header" "$row" >> "$index"
  fi
}

summarize-yt() {
  local url="${1:-$(wl-paste 2>/dev/null || xclip -selection clipboard -o 2>/dev/null || xsel --clipboard --output 2>/dev/null)}"
  local video_id
  video_id=$(_yt-video-id "$url")

  # Check if already fully summarized
  local existing
  existing=$(find ~/summarize-yt -mindepth 2 -maxdepth 3 -type d -name "$video_id" 2>/dev/null | head -1)
  if [[ -n "$existing" && -f "$existing/transcript.md" && -f "$existing/metadata.md" && -f "$existing/summary.md" ]]; then
    echo "Already summarized: $existing"
    local cached_title=$(grep -m1 '^\- \*\*Title:\*\*' "$existing/metadata.md" 2>/dev/null | sed 's/^- \*\*Title:\*\* //')
    glow "$existing/summary.md"
    return 0
  fi

  local transcript
  transcript=$(~/.local/bin/yt-transcript-venv/bin/python3 ~/.local/bin/yt-transcript.py --print --tor "$video_id") || return 1
  echo "Fetched transcript."

  # Metadata via Tor
  local meta_json title=""
  meta_json=$(yt-dlp --proxy socks5://localhost:9050 --dump-json --no-download "$url" 2>/dev/null)
  if [[ -n "$meta_json" ]]; then
    title=$(echo "$meta_json" | jq -r '.title // ""')
    echo "Fetched metadata."
  fi

  # Auto-categorize + generate short description
  local categories
  categories=$(find ~/summarize-yt -name "summary.md" -printf '%P\n' | sed 's|/[^/]*/summary\.md$||' | sort -u | tr '\n' ' ')
  local classify_input="${title:+Title: $title\n\n}$(printf '%.500s' "$transcript")"
  local classify_result classify_prompt
  classify_prompt="Classify this YouTube video. Respond with EXACTLY two lines, nothing else:
Line 1: one category path from: ${categories}
Line 2: short description (5-10 words) for an index table

If no category fits, invent a new lowercase-hyphenated slug on line 1."
  local session_name="summary: ${title:-$video_id}"
  classify_result=$(printf '%b' "$classify_input" \
    | claude --model claude-haiku-4-5-20251001 --dangerously-skip-permissions -n "$session_name" -p "$classify_prompt")
  local category about attempt
  for attempt in 1 2 3; do
    if [[ $attempt -gt 1 ]]; then
      echo "Categorization retry $attempt/3..." >&2
      classify_result=$(printf '%b' "$classify_input" \
        | claude --model claude-haiku-4-5-20251001 --dangerously-skip-permissions -n "$session_name" -p "$classify_prompt")
    fi
    category=$(echo "$classify_result" | head -1 | tr -d '[:space:]')
    about=$(echo "$classify_result" | sed -n '2p')
    [[ -n "$category" ]] && break
  done
  if [[ -z "$category" ]]; then
    echo "Error: categorization failed after 3 attempts. Aborting." >&2
    return 1
  fi
  echo "Category: $category"

  # Save files
  local outdir=~/summarize-yt/${category}/${video_id}
  mkdir -p "$outdir"
  printf '%s\n' "$transcript" > "$outdir/transcript.md"
  if [[ -n "$meta_json" ]]; then
    _yt-format-metadata "$meta_json" > "$outdir/metadata.md"
  fi

  # Summarize
  printf '%s\n' "$transcript" \
    | claude --model claude-haiku-4-5-20251001 --dangerously-skip-permissions -n "$session_name" -p "Summarize this transcript to points made. Use proper markdown with # for the title, ## for major sections, ### for subsections, and bullet points for details." \
    | tee "$outdir/summary.md" | glow

  # Update INDEX.md
  _yt-update-index ~/summarize-yt/INDEX.md "$category" "$video_id" "$about"
  echo "Saved to $outdir/ (indexed under $category)"

  # Update semantic search index
  ~/.local/bin/semantic-index --incremental -q &
}

# Copy YouTube transcript to clipboard
alias yt-transcript='~/.local/bin/yt-transcript-venv/bin/python3 ~/.local/bin/yt-transcript.py --use-clipboard'

# Download YouTube audio as MP3
yt-mp3() { url=${1:-$(xclip -selection clipboard -o)}; yt-dlp --convert-subs srt --sub-langs "en.*" --cookies-from-browser brave --extractor-args "youtube:player_client=android" -x --audio-format mp3 "$url"; }
