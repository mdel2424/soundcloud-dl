#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

usage() {
    cat <<'EOF'
Usage: ./setup.sh [--nightly]

Install or update yt-dlp and its default dependencies in this folder's .venv.
Use --nightly for the newest site fixes. No sudo or system Python changes are used.
Requires Python 3.10+ with venv support, plus Internet access to PyPI.
Native ffmpeg and ffprobe are needed for MP3 conversion (see README.md).
EOF
}

pip_options=()
if [[ $# -gt 1 ]]; then
    usage >&2
    exit 2
fi
case "${1:-}" in
    '') ;;
    --nightly) pip_options+=(--pre) ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac

if ! command -v python3 >/dev/null 2>&1; then
    printf 'Python 3.10+ is required. See README.md for Linux package commands.\n' >&2
    exit 1
fi
if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))'; then
    printf 'Python 3.10+ is required.\n' >&2
    exit 1
fi

python="$project_dir/.venv/bin/python"
if [[ ! -x "$python" ]] || ! "$python" -m pip --version >/dev/null 2>&1; then
    if ! python3 -m venv "$project_dir/.venv"; then
        printf 'Could not create .venv. On Ubuntu/Debian install python3-venv, then rerun setup.\n' >&2
        exit 1
    fi
fi

if ! "$python" -m pip install --upgrade "${pip_options[@]}" -r "$project_dir/requirements.txt"; then
    printf 'yt-dlp installation failed. Check your Internet/PyPI connection and rerun setup.\n' >&2
    exit 1
fi

printf '\nyt-dlp version: '
"$python" -m yt_dlp --version

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
    printf '\nInstall native ffmpeg and ffprobe before downloading MP3s.\n' >&2
    printf 'Ubuntu/Debian: sudo apt install ffmpeg\nSee README.md for other distributions.\n' >&2
else
    printf '\nReady. Run ./download.sh with a SoundCloud URL.\n'
fi
