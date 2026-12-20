#!/usr/bin/env bash
# yt2cd.sh — download every track of a YouTube playlist as MP3 into ~/Downloads/<playlist name>/
# Works with a regular (free) YouTube account or no account at all: no Premium needed.
#
# Usage:
#   ./yt2cd.sh "https://www.youtube.com/playlist?list=XXXXXXXX"
#   ./yt2cd.sh -n 15 "https://..."        # only the first 15 tracks
#   ./yt2cd.sh -o ~/Downloads/MyCD "https://www.youtube.com/playlist?list=XXXXXXXX"
#
# Works on a fresh Mac: if yt-dlp / ffmpeg / deno are not installed, standalone
# copies are downloaded once into ~/Library/Application Support/yt2cd/bin
# (no Homebrew, no admin password). Compatible with macOS's built-in bash 3.2.

set -euo pipefail

CD_MAX_SECONDS=$((80 * 60))   # a standard audio CD holds 80 minutes
OUT_DIR=""
MAX_TRACKS=""

usage() {
  echo "Usage: $0 [-o output_folder] [-n max_tracks] <youtube_playlist_url>" >&2
  exit 1
}

while getopts ":o:n:h" opt; do
  case "$opt" in
    o) OUT_DIR="$OPTARG" ;;
    n) MAX_TRACKS="$OPTARG" ;;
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

for tool in yt-dlp ffmpeg ffprobe deno; do
  command -v "$tool" >/dev/null 2>&1 || install_tool "$tool"
done

# keep our own yt-dlp copy current: YouTube changes often and old versions break
if [[ "$(command -v yt-dlp)" == "$TOOLS_DIR/yt-dlp" ]]; then
  yt-dlp --update >/dev/null 2>&1 || true
fi

# --- output folder ----------------------------------------------------------
if [[ -z "$OUT_DIR" ]]; then
  echo "→ Reading playlist info…"
  TITLE=$(yt-dlp --flat-playlist --skip-download --print "%(playlist_title)s" "$URL" 2>/dev/null | head -n 1 || true)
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

yt-dlp \
  --yes-playlist \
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
  "$URL" || echo "⚠ Some tracks could not be downloaded (private, deleted or region-blocked videos are skipped)."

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
if (( total > CD_MAX_SECONDS )); then
  echo "⚠ That is longer than 80 minutes: it will not fit on one audio CD. Remove some tracks first."
fi
echo "  Folder: $OUT_DIR"
open "$OUT_DIR" 2>/dev/null || true
