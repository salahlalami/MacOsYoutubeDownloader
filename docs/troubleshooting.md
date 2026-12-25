# Troubleshooting

Common problems, causes, and fixes for YT TV Downloader.

## Missing CLI binaries

**Symptom:** Orange "Missing CLI binaries" banner at the top of the window; downloads and inspections fail with "Missing CLI binaries. Install: brew install yt-dlp ffmpeg".

**Cause:** `yt-dlp`, `ffmpeg`, and/or `ffprobe` are not found on the app's search `PATH`:

```
/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
```

**Fix:**

```bash
brew install yt-dlp ffmpeg
```

Then click **Re-check** in the banner, or relaunch the app. Verify with:

```bash
command -v yt-dlp ffmpeg ffprobe
```

If the binaries exist in a non-standard location, add that directory to your shell profile or update `cliPATH` in `DownloadManager.swift` and regenerate/build.

---

## Inspection fails — "Invalid YouTube URL"

**Cause:** The URL host is not `youtube.com` or `youtu.be`, or it's malformed.

**Fix:** Use a full watch URL (`https://www.youtube.com/watch?v=ID`) or short URL (`https://youtu.be/ID`). Playlists and channel URLs are not supported (`--no-playlist` is enforced).

---

## Inspection fails — "Unsupported or unextractable URL"

**Cause:** `yt-dlp` could not extract the video (age-restricted, members-only, deleted, or YouTube changed its player).

**Fix:**
- Confirm the video is public and accessible in a browser without logging in.
- Update yt-dlp: `brew upgrade yt-dlp` (YouTube changes frequently).

---

## "This video is private" / "Video unavailable"

**Cause:** The video is private, unlisted-without-access, geo-restricted, or removed.

**Fix:** Use a publicly accessible URL. Geo-restricted videos may work if you configure yt-dlp with cookies/VPN outside the app; the app itself has no cookie support.

---

## "This content appears DRM-protected"

**Cause:** yt-dlp reported DRM / protected content.

**Fix:** DRM-protected videos (Widevine/FairPlay) cannot be downloaded. Choose a different video.

---

## "Network issue while reaching YouTube"

**Cause:** DNS failure, connection reset, or timeout reaching YouTube.

**Fix:** Check your internet connection, retry, or wait briefly if YouTube is rate-limiting you.

---

## "This video likely needs cookies/login"

**Cause:** YouTube requires sign-in to confirm age or the extractor needs cookies.

**Fix:** Use an unrestricted public URL. The app does not provide cookie/auth support; advanced users can run yt-dlp manually with `--cookies-from-browser`.

---

## "Rate-limited by YouTube (429)"

**Cause:** Too many requests to YouTube in a short time.

**Fix:** Wait several minutes before retrying. Avoid rapid repeated inspections/downloads of the same URL.

---

## "yt-dlp extraction issue (JS/runtime signature)"

**Cause:** YouTube updated its player JavaScript and yt-dlp's signature extraction is outdated.

**Fix:** Update yt-dlp immediately: `brew upgrade yt-dlp` or `yt-dlp -U`.

---

## "ffmpeg not found" during conversion

**Cause:** yt-dlp needed ffmpeg to merge formats but it isn't installed.

**Fix:** `brew install ffmpeg`, then retry the download.

---

## Download completes but file isn't H.264/AAC (no TV conversion offered)

**Symptom:** TV Compatibility Mode was on, but the completed file plays poorly on TV and no "Convert for TV" button appeared.

**Cause:** At the chosen resolution, no H.264 video format was available, so `compatibilityWarning` warned of a best-effort fallback, but ffprobe reported codecs the app considered acceptable, or conversion was not queued.

**Fix:**
- Manually transcode with ffmpeg (see `docs/cli-reference.md`).
- Or pick a lower resolution where H.264 is more likely available (e.g. 1080p instead of 2160p).

---

## Download is slow

**Fix:**
- Ensure **Fast Parallel Download** is on (`--concurrent-fragments 8`).
- Choose a lower resolution (less data).
- Check your network speed.
- Some YouTube throttles individual connections; parallel fragments help mitigate this.

---

## App won't build in Xcode

| Symptom | Likely cause | Fix |
|---------|--------------|-----|
| "file not found" for source files | `SOURCE_FILES` out of sync with disk | Run `python3 gen_project.py` |
| Scheme missing | Workspace/project not regenerated | Run `python3 gen_project.py`, reopen workspace |
| SwiftUI compile errors | Xcode too old | Use Xcode 15.0+, macOS 13.0+ SDK |
| Codesigning errors | No signing identity | Set "Signing & Capabilities" to "Automatic" or add a team |

---

## History not persisting

**Cause:** `UserDefaults` write failure or corrupted plist.

**Fix:** The app silently ignores encoding failures. Try clearing history and adding new entries. If preferences (output folder, toggles) also don't persist, check `~/Library/Preferences/com.yttvdownloader.app.plist` permissions.

---

## Output folder reverts to ~/Movies

**Cause:** The saved folder path no longer exists (deleted or moved).

**Fix:** The app falls back to `FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first!`. Re-choose the folder with **Choose…**.

---

## Cancel leaves partial files

**Behavior:** Cancel removes `.part`, `.ytdl`, `.tmp`, and fragment files newer than the download start time in the output directory. Older fragments or files with unrelated names are left untouched.

**Fix:** Manually delete leftover fragments in the output folder.

---

## Getting help

- Check the exact command: expand **Command Preview** in the app and run it in Terminal to see raw yt-dlp output.
- `yt-dlp` issues: https://github.com/yt-dlp/yt-dlp
- `ffmpeg` issues: https://ffmpeg.org/
- For app bugs, open an issue in this repository with the command preview, macOS version, and steps to reproduce.
