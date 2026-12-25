# CLI reference

Reference for the command-line tools YT TV Downloader depends on, the exact commands it builds, and how to run them manually.

## Required binaries

| Binary | Purpose | Install |
|--------|---------|---------|
| `yt-dlp` | Video extraction and download | `brew install yt-dlp` |
| `ffmpeg` | TV-compatible transcoding (H.264 + AAC) | `brew install ffmpeg` |
| `ffprobe` | Stream codec inspection | included with `ffmpeg` |

The app locates them via `command -v` using this `PATH`:

```
/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
```

## Commands the app builds

### Format inspection

Run before every download to discover available formats:

```bash
yt-dlp -J --no-playlist --no-warnings "https://www.youtube.com/watch?v=VIDEO_ID"
```

The app decodes the JSON output into `VideoInfo` (title, duration, thumbnail, formats, detected heights).

### Download

The `DownloadManager.buildDownloadCommand` constructs:

```bash
yt-dlp -o "<output>/<Title>_TV.%(ext)s" \
  --no-playlist \
  --no-warnings \
  --newline \
  --progress \
  --merge-output-format mp4 \
  [--concurrent-fragments 8] \
  [-S "res:N[,vcodec:h264,acodec:aac]"] \
  [-f "bv*[height<=N][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=N]+ba/b"] \
  "<URL>"
```

Mode | Extra flags
-----|------------
TV compatibility on, height N | `-S "res:N,vcodec:h264,acodec:aac"` + `-f "bv*[height<=N][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=N]+ba/b"`
TV compatibility off, height N | `-S "res:N"` + `-f "bv*[height<=N]+ba/b"`
No height (best available) | `-f "bv*+ba/b"`
Fast parallel | `--concurrent-fragments 8`

Notes:

- `-o .../%(ext)s` lets yt-dlp choose the container; the app merges to MP4 (`--merge-output-format mp4`).
- The output template is `<Title>_TV.%(ext)s` (sanitized filename).
- Progress is parsed from stdout lines like `[download]  45.2% of 123.45MiB at 1.23MiB/s ETA 0:10`.

### Codec probe

After download, the app probes the file with ffmpeg:

```bash
ffprobe -v error -show_entries stream=codec_type,codec_name -of json "<file.mp4>"
```

TV-compatible means video codec `h264` and audio codec `aac`. If not, conversion is queued.

### TV conversion

Run when TV compatibility was requested and the file needs transcoding:

```bash
ffmpeg -i "<input.mp4>" \
  -c:v h264_videotoolbox \
  -pix_fmt yuv420p \
  -b:v <bitrate> \
  -c:a aac \
  -b:a 192k \
  -movflags +faststart \
  -y \
  "<input>.tv.mp4"
```

Bitrate by target height:

| Height | Video bitrate |
|--------|---------------|
| < 1080p | 3500k |
| 1080p – 1439p | 5500k |
| 1440p – 2159p | 8500k |
| ≥ 2160p | 14000k |

Audio is always 192k AAC. `h264_videotoolbox` uses Apple hardware encoding (macOS only). The app then deletes the original and renames `.tv.mp4` back to the original path.

## Manual yt-dlp examples

### Download best 1080p with H.264/AAC

```bash
yt-dlp -o "%(title)s_1080p.%(ext)s" --no-playlist --merge-output-format mp4 \
  -S "res:1080,vcodec:h264,acodec:aac" \
  -f "bv*[height<=1080][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=1080]+ba/b" \
  "https://www.youtube.com/watch?v=VIDEO_ID"
```

### Download best available quality

```bash
yt-dlp -o "%(title)s.%(ext)s" -f "bv*+ba/b" --merge-output-format mp4 \
  "https://www.youtube.com/watch?v=VIDEO_ID"
```

### List available formats for a URL

```bash
yt-dlp -F "https://www.youtube.com/watch?v=VIDEO_ID"
```

### Update yt-dlp

YouTube changes frequently; keep yt-dlp current:

```bash
brew upgrade yt-dlp
# or
yt-dlp -U
```

## Manual ffmpeg examples

### Transcode any file to TV-compatible MP4 (1080p)

```bash
ffmpeg -i "input.mkv" -c:v h264_videotoolbox -pix_fmt yuv420p -b:v 5500k \
  -c:a aac -b:a 192k -movflags +faststart -y "output_TV.mp4"
```

### Software fallback (if VideoToolbox unavailable)

```bash
ffmpeg -i "input.mkv" -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium \
  -c:a aac -b:a 192k -movflags +faststart -y "output_TV.mp4"
```

## Environment

The app sets `PATH` on each `Process`:

```swift
process.environment = ["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"]
```

If you run yt-dlp/ffmpeg manually from Terminal, ensure your shell `PATH` includes `/opt/homebrew/bin` (Apple Silicon) or `/usr/local/bin` (Intel).

## Exit codes the app handles

- `0` — success.
- Non-zero — treated as failure; stderr is captured and mapped to a user-friendly message by `userFriendlyMessage(from:)`.
