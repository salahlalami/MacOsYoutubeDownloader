# Architecture

System design, component responsibilities, and data flow for YT TV Downloader.

## Overview

YT TV Downloader is a single-window macOS SwiftUI application. Its job is to take a YouTube URL, inspect available formats, download the best matching video/audio, optionally transcode to TV-compatible H.264 + AAC MP4, and record the result in a local history store.

All heavy lifting is delegated to three command-line binaries located on `PATH`:

- **yt-dlp** — video extraction and download
- **ffprobe** — stream codec inspection
- **ffmpeg** — TV-compatible transcoding

The Swift side owns the UI, state machine, process orchestration, and result persistence.

---

## Component diagram (logical)

```
┌─────────────────────────────────────────────────────────────┐
│                   ContentView (SwiftUI)                     │
│  ┌─────────────┐  ┌─────────────────────────────────────┐   │
│  │  Tab bar    │  │           DownloadTabView           │   │
│  │  (tabs +)   │  │  URL → inspect → options → download │   │
│  └─────────────┘  │  progress → complete → history add  │   │
│                   └─────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                                    │
                                    ▼ (ObservedObject)
┌─────────────────────────────────────────────────────────────┐
│              DownloadManager (@MainActor)                   │
│  • checkBinaries()                                           │
│  • inspectFormats()  → yt-dlp -J                             │
│  • download()       → yt-dlp (progress parsing)              │
│  • convertForTV()   → ffmpeg                                 │
│  • probeCodec()     → ffprobe                                │
│  • cancel() / cleanupPartialFiles()                          │
└─────────────────────────────────────────────────────────────┘
                                    │
          ┌───────────────┬─────────┼─────────┬───────────────┐
          ▼               ▼         ▼         ▼               ▼
   ┌──────────┐    ┌──────────┐ ┌────────┐ ┌──────────┐  ┌────────┐
   │ yt-dlp   │    │ ffprobe  │ │ ffmpeg │ │ History  │  │ UserD. │
   │ -J / dl  │    │ codecs   │ │ trans. │ │ Store    │  │ (prefs)│
   └──────────┘    └──────────┘ └────────┘ └──────────┘  └────────┘
```

---

## Key components

### `YT_TV_DownloaderApp` (`App.swift`)

The `@main` entry point. Creates a `WindowGroup` hosting `ContentView`, sets a title-bar window style, unified compact toolbar, and disables the default "New Item" command group. No app logic lives here — it is purely the SwiftUI scene root.

### `ContentView` / `DownloadTabView` (`Views/ContentView.swift`)

- **`ContentView`** owns the tab bar (`DownloadTab` array), the active-tab `selectedID`, and the `HistoryStore`. Tabs stay alive in the background so in-flight downloads continue running when the user switches tabs.
- **`DownloadTabView`** is the per-tab download UI. It owns its own `DownloadManager` instance (`@StateObject`), URL input, inspection, resolution selection, toggles (TV compatibility, fast parallel), output folder, action buttons, progress display, completion actions, and the collapsible command-preview box.
- Supporting views: `ResolutionChip`, `FolderPickerView`, `HistoryView`.

### `DownloadManager` (`DownloadManager.swift`)

The central `@MainActor ObservableObject`. Responsibilities:

| Responsibility | Details |
|---|---|
| Binary availability | `checkBinaries()` locates `yt-dlp`, `ffmpeg`, `ffprobe` via `command -v`. |
| Format inspection | `inspectFormats()` runs `yt-dlp -J`, parses into `VideoInfo`. |
| Download | `download()` builds a `yt-dlp` argument array, runs it, parses progress lines, resolves the output file, probes codecs, and optionally queues TV conversion. |
| TV conversion | `convertForTV()` runs `ffmpeg` with `h264_videotoolbox` + `aac`, replaces the source file. |
| Cancellation | `cancel()` terminates the process and cleans partial files (`*.part`, `*.ytdl`, `*.tmp`, fragment files). |
| State | Publishes `DownloadState`, `binaryStatus`, `commandPreview`, `isInspecting`, `conversionPendingURL`, `compatibilityWarning`. |
| Preferences | `outputFolderURL`, `tvCompatibilityMode`, `fastParallel` are synced to `UserDefaults`. |

Process execution uses `Process` with pipes, wrapped in `withCheckedThrowingContinuation` for async/await. A `ThreadSafeFlag` guarantees the continuation resumes exactly once.

### `Models.swift`

- **`VideoInfo` / `Format`** — Codable models decoded from `yt-dlp -J` JSON. `VideoInfo.detectedHeights` returns unique sorted heights; `approximateFilesize` gives a best-guess byte count.
- **`CodecInfo`** — `isTVCompatible` is true when video is `h264` and audio is `aac`.
- **`TaskPhase`** — lifecycle phases: `idle`, `inspecting`, `downloading`, `merging`, `checkingCodec`, `converting`, `done`, `error`.
- **`DownloadState`** — the full state machine (`idle`, `inspecting`, `inspectingFailed`, `ready`, `downloading(...)`, `completed`, `failed`, `cancelled`).
- **`DownloadJob`** — a download record (not currently persisted beyond history).
- **`BinaryStatus`** — `available(path:)` / `missing`.
- **`HistoryStore`** — `@MainActor` ObservableObject persisting `HistoryItem` records to `UserDefaults` as JSON; supports add/remove/clear with de-duplication by file path.
- **Helpers** — `Array.uniqued()`, `Int.formatDuration()`, `Int64.byteCount`, `String.sanitizedFileName()`.

### `YTDLPParser` (`YTDLPParser.swift`)

Static parsing utilities:

- `parseVideoInfo(_:)` — decodes `yt-dlp -J` JSON into `VideoInfo`.
- `parseCodecInfo(_:)` — decodes `ffprobe` stream JSON into `CodecInfo`.
- `parseProgress(_:)` — regex-parses yt-dlp progress lines (`[download] 45.2% of ... at ... ETA ...`) into `(percent, speed, eta, size)`.

---

## Data flow

### 1. Format inspection

```
User pastes URL → checkFormats()
        │
        ▼
DownloadManager.inspectFormats(url:)
        │
        ├─ validates youtube.com / youtu.be host
        ├─ verifies all binaries present
        ├─ runs: yt-dlp -J --no-playlist --no-warnings <URL>
        │       │
        │       ▼
        │  YTDLPParser.parseVideoInfo(data) → VideoInfo
        │
        ▼
state = .ready(VideoInfo)
        │
        ▼
UI shows video title, thumbnail, duration, detected resolutions
```

### 2. Download

```
startDownload()
        │
        ▼
DownloadManager.download(url, targetHeight, tvCompat, fastParallel, outputURL)
        │
        ├─ builds yt-dlp args:
        │    -o <template>.%(ext)s --no-playlist --no-warnings --newline --progress
        │    --merge-output-format mp4 [--concurrent-fragments 8]
        │    -S res:N[,vcodec:h264,acodec:aac]
        │    -f bv*[height<=N][vcodec^=avc1]+ba[acodec^=mp4a]/...
        │
        ▼
runs yt-dlp process; stdout lines parsed by YTDLPParser.parseProgress
        │
        ├─ state = .downloading(phase: .downloading, progress, speed, eta, size)
        ├─ on "Merging formats" → phase: .merging
        │
        ▼
process exit 0 → resolveDownloadedFile() → expectedOutputURL
        │
        ▼
checkAndHandleCodec() → ffprobe -show_entries stream=codec_type,codec_name -of json
        │
        ├─ TV compatible (h264 + aac) → state = .completed(url)
        ├─ TV incompatible + tvCompatibility → conversionPendingURL = url
        │                             → state = .completed (conversion pending)
        │                             → UI offers "Convert for TV"
        │
        ▼
HistoryStore.add(HistoryItem)  (persisted to UserDefaults)
```

### 3. TV conversion

```
convertForTV(outputURL:)
        │
        ▼
runs: ffmpeg -i <file> -c:v h264_videotoolbox -pix_fmt yuv420p -b:v <bitrate>
              -c:a aac -b:a 192k -movflags +faststart -y <file>.tv.mp4
        │
        bitrate by height: <1080 → 3500k, 1080-1440 → 5500k, 1440-2160 → 8500k, ≥2160 → 14000k
        │
        ▼
remove original, move .tv.mp4 → original path
        │
        ▼
state = .completed(url); conversionPendingURL = nil
```

### 4. Cancellation

```
cancel(removePartialFiles:)
        │
        ├─ currentProcess?.terminate() → interrupt after 1s
        ├─ cleanupPartialFiles() removes *.part / *.ytdl / *.tmp / fragments
        │   newer than downloadStartedAt in the output directory
        ▼
state = .cancelled
```

---

## State machine (`DownloadState`)

```
idle
  │ inspectFormats()
  ▼
inspecting
  ├─ success ──▶ ready(VideoInfo) ─────┐
  │                                     │ startDownload()
  └─ failure ─────▶ inspectingFailed   ▼
                                         downloading(downloading,...)
                                         │ progress updates
                                         ├─ merging phase
                                         │ process exit 0
                                         ▼
                              checkCodec → completed(url)
                                          │ (conversion pending?)
                                          ├─ yes ──▶ convertForTV → completed(url)
                                          │
                                          ├─ failure ──▶ failed(String)
                                          │
                                          └─ cancel ─────▶ cancelled
```

---

## Threading & concurrency model

- `DownloadManager` and `HistoryStore` are `@MainActor` — all published state and UI-bound mutations happen on the main actor.
- yt-dlp/ffmpeg/ffprobe run asynchronously via `Task` and `withCheckedThrowingContinuation`.
- Pipe readability handlers capture buffers (`ThreadSafeBufferState`, `ThreadSafeDataBuffer`) and dispatch line handling back to the main actor via `Task { @MainActor ... }`.
- Process termination uses a `ThreadSafeFlag` (`resumeFlag`) so `terminationHandler` resumes the continuation exactly once, even if called multiple times.

---

## Persistence

| Data | Mechanism | Location |
|------|-----------|----------|
| Output folder URL | `UserDefaults` (`outputFolderURL`) | `~/Library/Preferences/com.yttvdownloader.app.plist` |
| TV compatibility mode | `UserDefaults` (`tvCompatibilityMode`) | same |
| Fast parallel toggle | `UserDefaults` (`fastParallel`) | same |
| Download history | `UserDefaults` (`downloadHistory`, JSON-encoded `HistoryItem` array) | same |

No database or Core Data. History survives relaunches; partial downloads do not resume.

---

## Security & sandbox notes

- The app is **not sandboxed** (no `com.apple.app-sandbox` entitlement), so it can write to user-selected folders via `NSOpenPanel` / `NSWorkspace`.
- `NSWorkspace.activateFileViewerSelecting([:])` is used to reveal files/folders in Finder.
- URLs are validated against `youtube.com` / `youtu.be` hosts before being passed to `yt-dlp`.
- Shell arguments are passed as an array to `Process.arguments` (not a shell string), avoiding shell injection; `shellEscape()` is used only for the display command preview.
