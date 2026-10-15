# soundcloud-dl

One Bash script to download individual tracks from the first 300 likes at
https://soundcloud.com/your-soundcloud-handle/likes on Linux, in SoundCloud's returned order.
Liked playlists are skipped, including all tracks inside them.
Requires Python 3.10+, venv support, FFmpeg, and ffprobe.

```bash
# Ubuntu / Debian dependencies:
sudo apt install python3 python3-venv ffmpeg

# Install or update yt-dlp to the latest nightly in a local .venv:
./download.sh --update

# Download:
./download.sh
```

MP3s with metadata and cover art go to `Music Files/Downloads` beside the script.
Completed tracks are saved in `.download-archive.txt` and skipped on later runs.
Skipped tracks and playlists count toward the first 300; older likes are not
downloaded to fill gaps.
Existing music from before this archive may be downloaded again under new filenames.
Use `--simulate` to preview, `-P DIR` to change the destination, or
`--cookies-from-browser firefox` for your logged-in session.
Run `./download.sh --help` for more examples.
