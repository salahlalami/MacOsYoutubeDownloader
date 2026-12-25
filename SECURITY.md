# Security Policy

## Supported Versions

| Version | Supported          |
|---------|--------------------|
| 1.0.x   | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

We take the security of YT TV Downloader seriously. If you believe you have found a security vulnerability, please report it to us in a responsible manner.

### Please do NOT

- Disclose the vulnerability publicly (e.g., in GitHub issues, forums, or social media) before we have had a chance to address it.
- Attempt to access data that does not belong to you.
- Use vulnerability scanning tools against services you do not own.

### How to report

Please email the maintainer with a detailed description of the issue, including:

1. A summary of the vulnerability and its potential impact.
2. Steps to reproduce the issue (including sample commands, URLs, or screenshots if applicable).
3. The version of the app and macOS you are using.
4. Any suggested fix or mitigation (optional).

We will acknowledge receipt of your report within 5 business days and keep you informed of our progress as we investigate and remediate the issue.

## Security notes for users

- YT TV Downloader shells out to `yt-dlp`, `ffmpeg`, and `ffprobe`. Keep these tools up to date (`brew upgrade yt-dlp ffmpeg`) to benefit from security fixes.
- The app does not use App Sandbox and can write to any user-selected folder. Only download content you trust.
- The app stores download history and preferences in `UserDefaults` (an unencrypted plist). Do not store sensitive information in download titles or URLs.
- `yt-dlp` errors are surfaced via user-friendly messages; raw stderr is not displayed to end users.

## Disclosure policy

We follow coordinated vulnerability disclosure. Once a report is confirmed:

1. We will work on a fix and prepare a release.
2. We will credit the reporter (unless they wish to remain anonymous).
3. We will publish a security advisory describing the issue and the fix.
