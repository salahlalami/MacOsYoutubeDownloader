# FAQ

Frequently asked questions about YT TV Downloader.

## General

**Q: What does this app do?**
A: It downloads YouTube videos on macOS and converts them to TV-compatible MP4 (H.264 video + AAC audio), so they play on Apple TV, smart TVs, and media players.

**Q: Is it free / open source?**
A: The app itself is provided as-is. It depends on free open-source tools (`yt-dlp`, `ffmpeg`).

**Q: Which macOS versions are supported?**
A: macOS 13.0 (Ventura) and later. Built with Xcode 15 and SwiftUI.

## Requirements

**Q: Do I need to install anything before using the app?**
A: Yes — install the CLI dependencies via Homebrew:

```bash
brew install yt-dlp ffmpeg
```

The app checks for `yt-dlp`, `ffmpeg`, and `ffprobe` on launch and shows a banner if any are missing.

**Q: Do I need an Apple Developer account?**
A: No, not to build and run locally on your own Mac. You only need a team if you want to code-sign or distribute outside your machine.

## Usage

**Q: What resolutions are available?**
A: 720p, 1080p, 1440p, and 2160p presets, plus any other heights `yt-dlp` detects for the video. Choose the highest one the video actually offers.

**Q: Can I download playlists?**
A: No. The app passes `--no-playlist` and only handles single video URLs (`youtube.com/watch?v=...` or `youtu.be/...`).

**Q: Where are downloads saved?**
A: To your chosen output folder (default: `~/Movies`). Files are named `<Sanitized Title>_TV.mp4`.

**Q: Can I run multiple downloads at once?**
A: Yes — open multiple tabs (+ / ⌘T). Each tab is an independent download that keeps running in the background.

**Q: Does history survive quitting the app?**
A: Yes. History is saved to `UserDefaults` and restored on launch.

**Q: What is "TV Compatibility Mode"?**
A: It requests H.264 video + AAC audio so the MP4 plays on TVs. If H.264 isn't available at your chosen resolution, the app warns you and offers a **Convert for TV** step afterward (ffmpeg transcoding via Apple VideoToolbox).

**Q: What is "Fast Parallel Download"?**
A: It passes `--concurrent-fragments 8` to yt-dlp, downloading up to 8 fragments in parallel for faster transfers.

**Q: Can I see the exact command being run?**
A: Yes — expand **Command Preview** at the bottom of the download form and click **Copy Command**.

## Troubleshooting quick answers

**Q: "Missing CLI binaries" banner appears.**
A: `brew install yt-dlp ffmpeg`, then click Re-check or relaunch.

**Q: Download fails with an extraction error.**
A: Update yt-dlp: `brew upgrade yt-dlp`. YouTube changes frequently and old versions break.

**Q: Video is private / unavailable / geo-restricted.**
A: Use a publicly accessible URL. The app does not support login or cookies.

**Q: File plays poorly on my TV.**
A: Use TV Compatibility Mode, or run **Convert for TV** after download. See `docs/cli-reference.md` for the manual ffmpeg command.

**Q: Where can I report bugs or request features?**
A: Open an issue in this repository with the command preview, macOS version, and steps to reproduce.

## Legal

Downloading YouTube content may be subject to YouTube's Terms of Service and copyright law. Use this app responsibly and only for content you have the right to download.
