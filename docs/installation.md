# Installation

How to build and run YT TV Downloader from source on macOS.

## System requirements

| Requirement | Minimum | Notes |
|-------------|---------|-------|
| macOS | 13.0 (Ventura) | Set in `Info.plist` / build settings (`MACOSX_DEPLOYMENT_TARGET`) |
| Xcode | 15.0 | Required to build SwiftUI / Swift 5 project |
| Swift | 5.0 | Set in build settings (`SWIFT_VERSION = 5.0`) |
| Homebrew | latest | Needed to install CLI dependencies |

## Step 1 — Install Homebrew (if missing)

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Follow the post-install instructions to add Homebrew to your `PATH` (especially on Apple Silicon, where Homebrew lives in `/opt/homebrew`).

## Step 2 — Install CLI dependencies

The app shells out to `yt-dlp`, `ffmpeg`, and `ffprobe`. Install all three:

```bash
brew install yt-dlp ffmpeg
```

Verify they are on your `PATH`:

```bash
command -v yt-dlp ffmpeg ffprobe
```

Expected output (paths may differ):

```
/opt/homebrew/bin/yt-dlp
/opt/homebrew/bin/ffmpeg
/opt/homebrew/bin/ffprobe
```

The app searches this `PATH` at runtime:

```
/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
```

If you install the binaries elsewhere, add the directory to your shell profile or update `cliPATH` in `DownloadManager.swift`.

## Step 3 — Generate the Xcode project

The `.xcodeproj`, `.xcworkspace`, and scheme are **generated**, not hand-maintained. Run from the repo root:

```bash
python3 gen_project.py
```

This creates:

```
YT TV Downloader/
├── YT TV Downloader.xcodeproj/
│   └── project.pbxproj
├── YT TV Downloader.xcworkspace/
│   └── contents.xcworkspacedata
└── YT TV Downloader.xcodeproj/
    └── xcshareddata/
        └── xcschemes/
            └── YT_TV_Downloader.xcscheme
```

Re-run `python3 gen_project.py` whenever you add, remove, or rename source files (they are listed in `SOURCE_FILES` inside the script).

## Step 4 — Open and build

```bash
open "YT TV Downloader/YT TV Downloader.xcworkspace"
```

In Xcode:

1. Select the **YT_TV_Downloader** scheme.
2. Choose a destination (your Mac, `My Mac`).
3. Press **⌘R** (Run) or **Product → Run**.

The first build compiles SwiftUI sources and links SwiftUI + Foundation frameworks.

## Step 5 — First launch

1. The app opens to the **Download** tab.
2. If `yt-dlp`, `ffmpeg`, or `ffprobe` are missing, an orange **"Missing CLI binaries"** banner appears at the top with the command `brew install yt-dlp ffmpeg` and a **Copy Command** button.
3. Install the missing tools, then click **Re-check** (or relaunch).
4. Default output folder is `~/Movies`. Change it with **Choose…** in the Output Folder section.

## Building from the command line

You can also build without opening Xcode using `xcodebuild`:

```bash
cd "YT TV Downloader"
xcodebuild -scheme YT_TV_Downloader -configuration Debug build
```

For a release build:

```bash
xcodebuild -scheme YT_TV_Downloader -configuration Release build
```

The `.app` bundle appears under `build/Release/` or `build/Debug/` (derived data path depends on Xcode settings).

## Portable distribution

The repo includes `YT_TV_Downloader-macOS-portable.zip` — a pre-built `.app` bundle that can be copied to `/Applications` and run on any compatible Mac (the CLI dependencies must still be installed separately via Homebrew).

## Uninstalling

- Drag `YT TV Downloader.app` from `/Applications` to the Trash.
- Remove preferences (optional):

```bash
defaults delete com.yttvdownloader.app
```

- The CLI tools (`yt-dlp`, `ffmpeg`) are independent and can be removed with `brew uninstall` if no longer needed.
