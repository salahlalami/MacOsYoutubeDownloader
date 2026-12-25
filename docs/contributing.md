# Contributing

Guidelines for contributing to YT TV Downloader. Thanks for helping improve the project!

## How to contribute

1. **Fork / clone** the repository.
2. **Create a branch** from `main` for your change: `git checkout -b feature/your-change`.
3. **Make your change** following the coding conventions below.
4. **Regenerate the Xcode project** if you added, removed, or renamed source files:

   ```bash
   python3 gen_project.py
   ```

5. **Test manually** (see the verification checklist in `docs/development.md`).
6. **Open a pull request** with a clear description of what changed and why.

## Coding conventions

- Swift 5 + SwiftUI. Target macOS 13.0+, Xcode 15.0+.
- `DownloadManager` and `HistoryStore` are `@MainActor`; keep UI-bound state on the main actor.
- Wrap `Process` in `withCheckedThrowingContinuation`; use `ThreadSafeFlag` for single-resume safety.
- Preferences auto-save to `UserDefaults`; history is JSON-encoded `UserDefaults`.
- Sanitize filenames with `String.sanitizedFileName()`.
- Map raw errors to user-friendly strings via `userFriendlyMessage(from:)`.
- Comment non-obvious logic (process lifecycle, threading). Keep UI view builders small and private.

## Pull request checklist

- [ ] Xcode project regenerated (`python3 gen_project.py`) if source files changed.
- [ ] App builds cleanly in Xcode (Debug and Release).
- [ ] Manual verification passed (inspect, download, TV convert, history, cancel, parallel tabs).
- [ ] `readme.md` and relevant `docs/` updated for user-facing changes.
- [ ] No build artifacts (`build/`, `.DS_Store`) included.

## License and legal note

This project downloads content from YouTube. Contributors and users are responsible for complying with YouTube's Terms of Service and applicable copyright law. Do not add features that circumvent DRM or access controls.
