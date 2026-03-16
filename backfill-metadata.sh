#!/usr/bin/env bash
# Backfill missing metadata.md for summarize-yt entries via yt-dlp through Tor
set -uo pipefail

BASEDIR=~/summarize-yt
LOG="$BASEDIR/backfill-metadata.log"
MAX_RETRIES=10
PROXY="socks5://localhost:9050"

tor_newnym() {
  python3 -c "
import socket
s = socket.create_connection(('127.0.0.1', 9051), timeout=5)
s.sendall(b'AUTHENTICATE \"\"\r\n')
resp = s.recv(256)
if not resp.startswith(b'250'):
    raise RuntimeError(f'Tor auth failed: {resp.decode().strip()}')
s.sendall(b'SIGNAL NEWNYM\r\n')
resp = s.recv(256)
if not resp.startswith(b'250'):
    raise RuntimeError(f'Tor NEWNYM failed: {resp.decode().strip()}')
s.close()
"
}

get_exit_ip() {
  curl -s --max-time 5 --socks5-hostname localhost:9050 https://api.ipify.org 2>/dev/null || echo "?"
}

fetch_metadata_json() {
  local video_id="$1"
  local url="https://www.youtube.com/watch?v=$video_id"
  local last_ip=""

  for attempt in $(seq 1 $MAX_RETRIES); do
    local exit_ip
    exit_ip=$(get_exit_ip)
    last_ip="$exit_ip"
    echo "  Attempt $attempt/$MAX_RETRIES via exit $exit_ip" >&2

    local result
    result=$(yt-dlp --proxy "$PROXY" --dump-json --no-download "$url" 2>/dev/null)
    if [[ -n "$result" ]]; then
      echo "$result"
      return 0
    fi

    echo "  Blocked, rotating Tor circuit..." >&2
    tor_newnym 2>/dev/null || true
    # Wait for new circuit
    for _ in $(seq 1 15); do
      sleep 2
      local new_ip
      new_ip=$(get_exit_ip)
      if [[ "$new_ip" != "?" && "$new_ip" != "$last_ip" ]]; then
        break
      fi
    done
  done

  return 1
}

echo "=== Metadata backfill started $(date) ===" | tee -a "$LOG"

# Source _yt-format-metadata from bashrc
source <(sed -n '/^_yt-format-metadata()/,/^}/p' ~/.bashrc)

count=0
total=$(find "$BASEDIR" -mindepth 2 -maxdepth 3 -type d | while read -r d; do
  b=$(basename "$d")
  echo "$b" | grep -qP '^[A-Za-z0-9_-]{11}$' || continue
  [ -f "$d/metadata.md" ] && continue
  [ -f "$d/summary.md" ] || continue
  echo "$b"
done | wc -l)

echo "Found $total entries missing metadata.md" | tee -a "$LOG"

for d in $(find "$BASEDIR" -mindepth 2 -maxdepth 3 -type d | sort); do
  b=$(basename "$d")
  echo "$b" | grep -qP '^[A-Za-z0-9_-]{11}$' || continue
  [ -f "$d/metadata.md" ] && continue
  [ -f "$d/summary.md" ] || continue

  count=$((count + 1))
  echo "[$count/$total] Fetching metadata for $b ..." | tee -a "$LOG"

  meta_json=$(fetch_metadata_json "$b")
  if [[ -n "$meta_json" ]]; then
    _yt-format-metadata "$meta_json" > "$d/metadata.md"
    title=$(echo "$meta_json" | jq -r '.title // "?"')
    echo "  OK: $title" | tee -a "$LOG"
  else
    echo "  FAIL: $b (all retries exhausted)" | tee -a "$LOG"
  fi

  sleep 1
done

echo "=== Metadata backfill finished $(date) ===" | tee -a "$LOG"
echo "Done: $count entries processed"
