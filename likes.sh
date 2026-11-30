#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
Usage: ./likes.sh [yt-dlp options]
       ./likes.sh --update

Download individual tracks from the first 300 SoundCloud likes as MP3 with
metadata and cover art.
Liked playlists are skipped; the order is the one SoundCloud returns.
Files go to "Music Files/Downloads" beside this script, even from another directory.
Completed tracks are recorded in .download-archive.txt and skipped on later runs.

Examples:
  ./likes.sh
  ./likes.sh --simulate
  ./likes.sh -P "$HOME/Music"
  ./likes.sh --cookies-from-browser firefox
  ./likes.sh --update

Run --update to install or update yt-dlp in this folder's .venv.
Requires Python 3.10+ with venv support, plus native ffmpeg and ffprobe.
Ubuntu/Debian: sudo apt install python3 python3-venv ffmpeg
Put your SoundCloud profile handle in .soundcloud-user beside this script.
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

handle_file="$project_dir/.soundcloud-user"
if [[ ! -r "$handle_file" ]]; then
    printf 'Create .soundcloud-user beside this script with your SoundCloud profile handle.\n' >&2
    exit 2
fi
handle=$(< "$handle_file")
if [[ ! "$handle" =~ ^[A-Za-z0-9_-]+$ ]]; then
    printf '.soundcloud-user must contain a SoundCloud profile handle by itself.\n' >&2
    exit 2
fi
collection_url="https://soundcloud.com/$handle/likes"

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
    --match-filters "playlist_webpage_url = $collection_url" \
    "$collection_url"
