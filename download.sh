#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
Usage: ./download.sh [yt-dlp options]
       ./download.sh --update

Download individual tracks from the first 300 likes at
https://soundcloud.com/your-soundcloud-handle/likes as MP3 with metadata and cover art.
Liked playlists are skipped; the order is the one SoundCloud returns.
Files go to "Music Files/Downloads" beside this script, even from another directory.
Completed tracks are recorded in .download-archive.txt and skipped on later runs.

Examples:
  ./download.sh
  ./download.sh --simulate
  ./download.sh -P "$HOME/Music"
  ./download.sh --cookies-from-browser firefox
  ./download.sh --update

Run --update to install or update yt-dlp in this folder's .venv.
Requires Python 3.10+ with venv support, plus native ffmpeg and ffprobe.
Ubuntu/Debian: sudo apt install python3 python3-venv ffmpeg
The likes URL and playlist positions 1-300 are fixed in this script.
EOF
}

python="$project_dir/.venv/bin/python"
case "${1:-}" in
    -h|--help)
        usage
        exit 0
        ;;
    -U|--update)
        if [[ $# -ne 1 ]]; then
            usage >&2
            exit 2
        fi
        if ! command -v python3 >/dev/null 2>&1 ||
            ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))'; then
            printf 'Python 3.10+ is required.\n' >&2
            exit 1
        fi
        if [[ ! -x "$python" ]] || ! "$python" -m pip --version >/dev/null 2>&1; then
            if ! python3 -m venv "$project_dir/.venv"; then
                printf 'Install Python venv support (python3-venv on Ubuntu/Debian), then retry.\n' >&2
                exit 1
            fi
        fi
        exec "$python" -m pip install --upgrade --pre yt-dlp
        ;;
esac

if [[ -x "$python" ]] && "$python" -c 'import yt_dlp' >/dev/null 2>&1; then
    downloader=("$python" -m yt_dlp)
elif command -v yt-dlp >/dev/null 2>&1; then
    downloader=(yt-dlp)
else
    printf 'yt-dlp is missing. Run this script with --update first.\n' >&2
    exit 1
fi

# Do not use --ignore-errors: failed postprocessing must not enter the archive.
# Only allow entries whose parent collection is the likes page, skipping liked sets.
exec "${downloader[@]}" \
    --ignore-config \
    --use-extractors 'soundcloud.*,generic' \
    --no-abort-on-error \
    --format 'bestaudio/best' \
    --extract-audio \
    --audio-format mp3 \
    --audio-quality 0 \
    --embed-metadata \
    --embed-thumbnail \
    --convert-thumbnails jpg \
    --paths "$project_dir/Music Files/Downloads" \
    --output '%(uploader,artist|Unknown).60B - %(title).120B [%(id)s].%(ext)s' \
    --download-archive "$project_dir/.download-archive.txt" \
    --cache-dir "$project_dir/.cache/yt-dlp" \
    "$@" \
    --playlist-items '1:300' \
    --match-filters 'playlist_webpage_url = https://soundcloud.com/your-soundcloud-handle/likes' \
    'https://soundcloud.com/your-soundcloud-handle/likes'
