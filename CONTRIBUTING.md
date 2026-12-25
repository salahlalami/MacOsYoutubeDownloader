# Contributing to YT TV Downloader

Thanks for your interest in contributing to YT TV Downloader! This is an open source project licensed under the [GNU Affero General Public License v3.0 (AGPL-3.0)](LICENSE).

## Getting started

1. **Fork** the repository on GitHub.
2. **Clone** your fork: `git clone https://github.com/<your-username>/youtubeDowloader.git`
3. **Create a branch**: `git checkout -b feature/your-change`
4. **Make your changes** following the [coding conventions](docs/contributing.md#coding-conventions).
5. **Regenerate the Xcode project** if you added/removed/renamed Swift source files:

   ```bash
   python3 gen_project.py
   ```

6. **Test manually** — see the verification checklist in [`docs/development.md`](docs/development.md#testing-strategy).
7. **Commit and push**: `git push origin feature/your-change`
8. **Open a pull request** against the `main` branch.

## Documentation

All detailed documentation lives in [`docs/`](docs/):

| Document | Purpose |
|----------|---------|
| [`docs/index.md`](docs/index.md) | Navigation overview |
| [`docs/architecture.md`](docs/architecture.md) | System design and data flow |
| [`docs/installation.md`](docs/installation.md) | Build and setup |
| [`docs/usage.md`](docs/usage.md) | User guide |
| [`docs/cli-reference.md`](docs/cli-reference.md) | yt-dlp/ffmpeg command reference |
| [`docs/development.md`](docs/development.md) | Developer workflow |
| [`docs/troubleshooting.md`](docs/troubleshooting.md) | Common issues |
| [`docs/contributing.md`](docs/contributing.md) | Deep contributor guide (AGPL-3.0, conventions, PR checklist) |
| [`docs/faq.md`](docs/faq.md) | Frequently asked questions |

For AI coding agent guidance, see [`CLAUDE.md`](CLAUDE.md).

## License

By contributing, you agree that your contributions will be licensed under the [AGPL-3.0](LICENSE). See [`docs/contributing.md`](docs/contributing.md#license-notice) for what AGPL-3.0 means for contributors.

## Code of conduct

Please read and follow our [Code of Conduct](CODE_OF_CONDUCT.md).

## Security

See [SECURITY.md](SECURITY.md) for how to report security vulnerabilities.

## Legal note

This project downloads content from YouTube. Contributors and users are responsible for complying with YouTube's Terms of Service and applicable copyright law. **Do not add features that circumvent DRM or access controls.**
