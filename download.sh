#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
Usage: ./download.sh [yt-dlp options] URL [URL ...]
       ./download.sh --update [--nightly]

Download SoundCloud tracks, playlists, or likes as MP3 with metadata and cover art.
Files go to "Music Files/Downloads" beside this script, even from another directory.
Completed tracks are recorded in .download-archive.txt and skipped on later runs.

Examples:
  ./download.sh 'https://soundcloud.com/your-soundcloud-handle/likes'
  ./download.sh --simulate --playlist-end 3 'https://soundcloud.com/your-soundcloud-handle/likes'
  ./download.sh -P "$HOME/Music" 'https://soundcloud.com/artist/track'
  ./download.sh --cookies-from-browser firefox 'https://soundcloud.com/artist/track'
  ./download.sh --update --nightly

Run ./setup.sh first. All download arguments are passed to yt-dlp, so its standard
options (including --batch-file, --ffmpeg-location, and --no-download-archive) work.
See README.md for Linux dependencies and YouTube setup.
EOF
}

case "${1:-}" in
    ''|-h|--help)
        usage
        exit 0
        ;;
    -U|--update)
        shift
        exec "$project_dir/setup.sh" "$@"
        ;;
esac

python="$project_dir/.venv/bin/python"
if [[ ! -x "$python" ]] || ! "$python" -c 'import yt_dlp' >/dev/null 2>&1; then
    printf 'yt-dlp is not installed in this folder. Run: %s/setup.sh\n' "$project_dir" >&2
    exit 1
fi

# Keep defaults here, before user arguments, so standard yt-dlp overrides work.
# Do not use --ignore-errors: failed postprocessing must not enter the archive.
exec "$python" -m yt_dlp \
    --ignore-config \
    --no-abort-on-error \
    --format 'bestaudio/best' \
    --extract-audio \
    --audio-format mp3 \
    --audio-quality 0 \
    --embed-metadata \
    --embed-thumbnail \
    --convert-thumbnails jpg \
    --paths "$project_dir/Music Files/Downloads" \
    --output '%(uploader,artist|Unknown)s - %(title)s [%(id)s].%(ext)s' \
    --trim-filenames 200 \
    --download-archive "$project_dir/.download-archive.txt" \
    --cache-dir "$project_dir/.cache/yt-dlp" \
    "$@"
