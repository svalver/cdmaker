#!/usr/bin/env bash
# yt2cd.sh — download every track of a YouTube playlist as MP3 into ~/Downloads/<playlist name>/
# Works with a regular (free) YouTube account or no account at all: no Premium needed.
#
# Usage:
#   ./yt2cd.sh "https://www.youtube.com/playlist?list=XXXXXXXX"
#   ./yt2cd.sh -n 15 "https://..."        # only the first 15 tracks
#   ./yt2cd.sh -o ~/Downloads/MyCD "https://www.youtube.com/playlist?list=XXXXXXXX"
#   ./yt2cd.sh -c safari "https://..."    # use your browser's YouTube login (age-restricted videos)
#
# Works on a fresh Mac: if yt-dlp / ffmpeg / deno are not installed, standalone
# copies are downloaded once into ~/Library/Application Support/yt2cd/bin
# (no Homebrew, no admin password). Compatible with macOS's built-in bash 3.2.

set -euo pipefail

CD_MAX_SECONDS=$((80 * 60))   # a standard audio CD holds 80 minutes
OUT_DIR=""
MAX_TRACKS=""
BROWSER=""

usage() {
  echo "Usage: $0 [-o output_folder] [-n max_tracks] [-c safari|chrome|firefox|edge|brave] <youtube_playlist_url>" >&2
  exit 1
}

while getopts ":o:n:c:h" opt; do
  case "$opt" in
    o) OUT_DIR="$OPTARG" ;;
    n) MAX_TRACKS="$OPTARG" ;;
    c) BROWSER="$OPTARG" ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[[ $# -eq 1 ]] || usage
URL="$1"

# --- dependencies -----------------------------------------------------------
# Tools already on the system (e.g. from Homebrew) are used as-is. Anything
# missing is downloaded as a standalone binary into TOOLS_DIR.
TOOLS_DIR="${YT2CD_TOOLS_DIR:-$HOME/Library/Application Support/yt2cd/bin}"
export PATH="$TOOLS_DIR:$PATH"

case "$(uname -m)" in
  arm64) FF_ARCH=arm64; DENO_ARCH=aarch64 ;;
  *)     FF_ARCH=amd64; DENO_ARCH=x86_64 ;;
esac

fetch() {  # fetch <url> <dest>
  curl -fL --retry 3 --progress-bar -o "$2" "$1"
}

fetch_zip_binary() {  # fetch_zip_binary <url> <binary name>
  local tmp
  tmp=$(mktemp -d)
  fetch "$1" "$tmp/pkg.zip"
  unzip -q -o "$tmp/pkg.zip" -d "$tmp"
  mv "$(find "$tmp" -type f -name "$2" | head -n 1)" "$TOOLS_DIR/$2"
  rm -rf "$tmp"
}

install_tool() {
  local tool="$1"
  mkdir -p "$TOOLS_DIR"
  echo "→ $tool not found, downloading a standalone copy (one-time)…"
  case "$tool" in
    yt-dlp)
      fetch "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos" "$TOOLS_DIR/yt-dlp" ;;
    ffmpeg|ffprobe)
      fetch_zip_binary "https://ffmpeg.martin-riedl.de/redirect/latest/macos/$FF_ARCH/release/$tool.zip" "$tool" ;;
    deno)  # JavaScript runtime yt-dlp needs to read YouTube pages
      fetch_zip_binary "https://github.com/denoland/deno/releases/latest/download/deno-$DENO_ARCH-apple-darwin.zip" deno ;;
  esac
  chmod +x "$TOOLS_DIR/$tool"
  xattr -d com.apple.quarantine "$TOOLS_DIR/$tool" 2>/dev/null || true
}

# yt-dlp: always use our own copy and keep it current. YouTube changes often
# and an old yt-dlp installed some other way (pip, Homebrew…) may be broken.
[[ -x "$TOOLS_DIR/yt-dlp" ]] || install_tool yt-dlp
echo "→ Checking for yt-dlp updates…"
"$TOOLS_DIR/yt-dlp" --update >/dev/null 2>&1 || true

# ffmpeg, ffprobe, deno: an existing install is fine
for tool in ffmpeg ffprobe deno; do
  command -v "$tool" >/dev/null 2>&1 || install_tool "$tool"
done

COOKIE_ARGS=""
[[ -n "$BROWSER" ]] && COOKIE_ARGS="$BROWSER"

# --- playlist info ----------------------------------------------------------
# One quick pass over the playlist: its title (for the folder name) and the
# position/title of every video (to name failed tracks in the report).
echo "→ Reading playlist info…"
TRACKLIST=$(mktemp)
INFO_ERR=$(mktemp)
trap 'rm -f "$TRACKLIST" "$INFO_ERR"' EXIT
yt-dlp --flat-playlist --skip-download ${COOKIE_ARGS:+--cookies-from-browser "$COOKIE_ARGS"} \
  --print "%(playlist_title)s	%(playlist_index)s	%(id)s	%(title)s" "$URL" 2>"$INFO_ERR" > "$TRACKLIST" || true

if [[ ! -s "$TRACKLIST" ]]; then
  echo
  echo "✗ Could not open this playlist:"
  echo "    $URL"
  grep '^ERROR:' "$INFO_ERR" | tail -n 1 | sed 's/^/    /'
  echo
  LIST_ID=$(printf '%s' "$URL" | sed -n 's/.*[?&]list=\([A-Za-z0-9_-]*\).*/\1/p')
  if [[ -n "$LIST_ID" && ${#LIST_ID} -lt 18 ]]; then
    echo "  The playlist code in this link (list=$LIST_ID) looks cut off: playlist"
    echo "  codes are usually 34 characters long. Copy the full link again."
    echo "  Also check that:"
  else
    echo "  Check that:"
    echo "   • the link is complete (copy it again from the browser's address bar"
    echo "     or YouTube's Share → Copy link)"
  fi
  echo "   • the playlist is Public or Unlisted (Private playlists can't be read)"
  exit 1
fi

# --- output folder ----------------------------------------------------------
if [[ -z "$OUT_DIR" ]]; then
  TITLE=$(head -n 1 "$TRACKLIST" | cut -f1)
  [[ -z "$TITLE" || "$TITLE" == "NA" ]] && TITLE="YouTube Playlist $(date +%Y-%m-%d)"
  # keep the folder name filesystem-friendly
  SAFE_TITLE=$(printf '%s' "$TITLE" | tr '/:\\' '---' | sed 's/[[:space:]]*$//')
  OUT_DIR="$HOME/Downloads/$SAFE_TITLE"
fi
mkdir -p "$OUT_DIR"
echo "→ Saving MP3s to: $OUT_DIR"

# --- download ---------------------------------------------------------------
# Files are numbered by playlist position ("01 - Title.mp3") so the CD track
# order matches the playlist. Already-downloaded tracks are skipped on re-runs.
ITEMS=""
[[ -n "$MAX_TRACKS" ]] && ITEMS="1-$MAX_TRACKS"

LOG="$OUT_DIR/.errors.log"
# stderr (warnings/errors) is shown live and also saved to $LOG for the report
set +e
{ yt-dlp \
  --yes-playlist \
  ${COOKIE_ARGS:+--cookies-from-browser "$COOKIE_ARGS"} \
  ${ITEMS:+--playlist-items "$ITEMS"} \
  --ignore-errors \
  --no-overwrites \
  --extract-audio \
  --audio-format mp3 \
  --audio-quality 0 \
  --embed-metadata \
  --embed-thumbnail \
  --convert-thumbnails jpg \
  --parse-metadata "playlist_index:%(track_number)s" \
  --parse-metadata "playlist_title:%(album)s" \
  --download-archive "$OUT_DIR/.downloaded.txt" \
  --output "$OUT_DIR/%(playlist_index|0)02d - %(title)s.%(ext)s" \
  "$URL" 2>&1 1>&3 | tee "$LOG" >&2; } 3>&1
set -e

# --- failed tracks report ---------------------------------------------------
# yt-dlp error lines look like: "ERROR: [youtube] VIDEO_ID: reason"
FAILED="$OUT_DIR/failed-tracks.txt"
grep '^ERROR:' "$LOG" 2>/dev/null | awk -F'\t' -v tl="$TRACKLIST" '
  BEGIN { while ((getline line < tl) > 0) { split(line, f, "\t"); pos[f[3]] = f[2]; name[f[3]] = f[4] } }
  {
    msg = $0; sub(/^ERROR: /, "", msg); id = ""
    if (match(msg, /^\[[a-z:]+\] [A-Za-z0-9_-]+: /)) {
      head = substr(msg, 1, RLENGTH); msg = substr(msg, RLENGTH + 1)
      sub(/^\[[a-z:]+\] /, "", head); sub(/: $/, "", head); id = head
    }
    m = tolower(msg)
    if      (m ~ /private/)                                   why = "private video"
    else if (m ~ /confirm your age|age.restrict|inappropriate/) why = "age-restricted: re-run with -c safari (or chrome) while logged in to YouTube"
    else if (m ~ /not a bot|sign in to confirm/)              why = "YouTube asked to sign in: re-run later, or with -c safari (or chrome)"
    else if (m ~ /country|geo|region/)                        why = "blocked in your country"
    else if (m ~ /members|join this channel/)                 why = "channel members only"
    else if (m ~ /premiere|live event|will begin/)            why = "not released yet (premiere/live)"
    else if (m ~ /copyright|terminated|removed|deleted|unavailable|does not exist/) why = "deleted or no longer available"
    else if (m ~ /http error|timed out|connection|ssl|reset/)   why = "network/temporary error: just re-run the script"
    else                                                      why = msg
    if (id != "" && id in pos) label = sprintf("#%s %s", pos[id], name[id])
    else if (id != "")        label = "https://youtu.be/" id
    else                      label = "(general)"
    if (!seen[label]++) printf "  %s\n      → %s\n", label, why
  }' > "$FAILED" || true

# --- summary ----------------------------------------------------------------
total=0
count=0
shopt -s nullglob
for f in "$OUT_DIR"/*.mp3; do
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$f" 2>/dev/null || echo 0)
  total=$(awk -v a="$total" -v b="$d" 'BEGIN { printf "%.0f", a + b }')
  count=$((count + 1))
done

printf '\n✓ %d tracks, total length %d:%02d min\n' "$count" $((total / 60)) $((total % 60))
if [[ -s "$FAILED" ]]; then
  printf "\n⚠ %d track(s) could not be downloaded:\n" "$(grep -c "^  [^ ]" "$FAILED")"
  cat "$FAILED"
  echo "  (This list is saved in failed-tracks.txt. Re-running only retries the missing tracks.)"
else
  rm -f "$FAILED"
fi
if (( total > CD_MAX_SECONDS )); then
  echo "⚠ That is longer than 80 minutes: it will not fit on one audio CD. Remove some tracks first."
fi
echo "  Folder: $OUT_DIR"
open "$OUT_DIR" 2>/dev/null || true

# exit code 3 = some tracks need a YouTube login (the launcher offers a retry)
if [[ -s "$FAILED" ]] && grep -q 'with -c' "$FAILED" && [[ -z "$BROWSER" ]]; then
  exit 3
fi
