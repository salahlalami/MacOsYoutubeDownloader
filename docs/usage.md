# Usage guide

A walkthrough of using YT TV Downloader end to end.

## Interface overview

The window contains a single scrollable form:

1. **Header** — app name and subtitle ("YouTube → TV-compatible MP4 (H.264 + AAC)").
2. **Binary banner** (orange, appears only if `yt-dlp`/`ffmpeg`/`ffprobe` are missing).
3. **URL section** — paste a YouTube URL, then **Check Formats**.
4. **Video info** — thumbnail, title, duration, approximate filesize (appears after inspection).
5. **Target Resolution** — chips for 720p / 1080p / 1440p / 2160p plus any other detected heights.
6. **Options** — TV Compatibility Mode, Fast Parallel Download.
7. **Output Folder** — choose directory, reveal in Finder.
8. **Action** — Download MP4 (or Cancel Download while active).
9. **Progress** — phase, percentage, speed, size, ETA.
10. **Completion** — Reveal in Finder, Copy Path, Convert for TV (if needed).
11. **Command Preview** (collapsible) — the exact `yt-dlp` command being run, copyable.
12. **Tab bar** — multiple independent download tabs, History sheet.

## Basic workflow

### 1. Get a YouTube URL

Copy any public YouTube video URL (`youtube.com/watch?v=...` or `youtu.be/...`).

### 2. Paste and inspect

Paste the URL into the text field and click **Check Formats** (or press Return after pasting). The app:

- Validates it is a YouTube URL.
- Runs `yt-dlp -J --no-playlist --no-warnings`.
- Displays title, thumbnail, duration, approximate size, and detected resolutions.

If inspection fails, a red error banner explains why (unsupported URL, private video, geo-restriction, missing binaries, etc.).

### 3. Choose a resolution

Tap a resolution chip. Presets: **720p**, **1080p**, **1440p**, **2160p**. Any additional detected heights appear under "Other detected". Unavailable heights are shown dimmed and disabled.

### 4. Set options

| Toggle | Default | Effect |
|--------|---------|--------|
| TV Compatibility Mode | On | Prefers H.264 video + AAC audio; warns if H.264 isn't available at the chosen height and offers post-download conversion |
| Fast Parallel Download | On | Passes `--concurrent-fragments 8` to yt-dlp for faster segment downloads |

### 5. Choose output folder

Click **Choose…** and pick a folder. Default is `~/Movies`. Click **Reveal** to open the folder in Finder.

### 6. Download

Click **Download MP4**. The file is named `<Sanitized Title>_TV.mp4`. Progress shows phase, percent, speed, size, and ETA. You can switch tabs and start other downloads — each tab runs independently.

While downloading, the button becomes a red **Cancel Download**. Cancelling terminates the process and removes partial files.

### 7. Finish

When complete:

- **Reveal in Finder** — opens the folder containing the MP4.
- **Copy Path** — copies the file path to the clipboard.
- **Convert for TV** — appears if the downloaded file isn't H.264/AAC. Runs `ffmpeg` to transcode to TV-compatible MP4 (replaces the original).

Every completed download is added to **History** (button in the tab bar). History survives app restarts.

## Multiple tabs

Click **+** (or ⌘T) to open a new download tab. Each tab has its own `DownloadManager`, URL, state, and in-flight download. Close a tab with its `×` (requires at least one tab to remain).

Tabs stay alive in the background: starting a download in one tab, then switching to another, does not interrupt it.

## History

Click **History** in the tab bar to open the history sheet. Each entry shows:

- Title
- Resolution and date
- File path
- Buttons: Reveal in Finder, Copy URL, Remove

Use **Clear All** to empty the history.

## Command preview

Expand **Command Preview** at the bottom of the download form to see the exact `yt-dlp` invocation:

```
yt-dlp -o "/Users/.../Movies/Video_TV.%(ext)s" --no-playlist --no-warnings --newline --progress --merge-output-format mp4 --concurrent-fragments 8 -S "res:1080,vcodec:h264,acodec:aac" -f "bv*[height<=1080][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=1080]+ba/b" "https://..."
```

Click **Copy Command** to paste it into Terminal for debugging or manual reruns.

## Preferences (remembered across launches)

- Output folder
- TV Compatibility Mode (on/off)
- Fast Parallel Download (on/off)

These are stored in `UserDefaults` under bundle ID `com.yttvdownloader.app`.

## Tips

- **4K downloads** require a video that has a 2160p format and may take a while; ensure sufficient disk space.
- **TV compatibility**: if you see the warning *"H.264 may be unavailable at Np"*, download anyway and use **Convert for TV** afterward, or pick a lower height.
- **Rate limiting**: if YouTube returns HTTP 429 / "too many requests", wait a few minutes or use cookies with yt-dlp manually.
- **Command preview** is useful for reproducing a download outside the app.

## Error reference

See `docs/troubleshooting.md` for a table of common errors and fixes.
