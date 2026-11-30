# soundcloud-dl

Bash scripts for downloading individual tracks from the first 300 SoundCloud
likes or from all reposts on Linux, in the order SoundCloud returns them.
Both scripts skip playlists and the tracks inside them.
They require Python 3.10+, venv support, FFmpeg, and ffprobe.

```bash
# Ubuntu / Debian dependencies:
sudo apt install python3 python3-venv ffmpeg

# Install or update yt-dlp to the latest nightly in a local .venv:
./likes.sh --update

# Set your SoundCloud profile handle. Replace the example with your own:
printf '%s\n' 'your-soundcloud-handle' > .soundcloud-user

# Download:
./likes.sh
./reposts.sh
```

Both scripts read `.soundcloud-user` beside the scripts. Git ignores this file.

MP3s include metadata and cover art. Likes go to `Music Files/Downloads`.
The likes script records completed tracks in `.download-archive.txt` and skips
them on later runs. Skipped tracks and playlists count toward the first 300.
Existing music from before the archive may be downloaded again under new filenames.
Reposts go to `Music Files/Reposts` and are processed on every run.

Use `--simulate` to preview, `-P DIR` to change the destination, or
`--cookies-from-browser firefox` for your logged-in session. Run either script
with `--help` for more examples.
