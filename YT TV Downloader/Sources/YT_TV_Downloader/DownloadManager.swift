import Foundation
import SwiftUI

private final class ThreadSafeFlag {
    private let lock = NSLock()
    private var value = false

    func setIfUnset() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if value { return false }
        value = true
        return true
    }
}

private final class ThreadSafeBufferState {
    private let lock = NSLock()
    private var stderrData = Data()
    private var pendingChunk = ""

    func appendStderr(_ data: Data) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        stderrData.append(data)
        guard let chunk = String(data: data, encoding: .utf8) else { return [] }
        pendingChunk += chunk
        return DownloadManager.extractLines(from: &pendingChunk)
    }

    func flushPendingLines() -> [String] {
        lock.lock()
        defer { lock.unlock() }
        return DownloadManager.extractLines(from: &pendingChunk, flushRemainder: true)
    }

    func errorOutput() -> String {
        lock.lock()
        defer { lock.unlock() }
        return String(data: stderrData, encoding: .utf8) ?? ""
    }
}

private final class ThreadSafeDataBuffer {
    private let lock = NSLock()
    private var data = Data()

    func append(_ chunk: Data) {
        lock.lock()
        data.append(chunk)
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}

/// Manages yt-dlp, ffmpeg, and ffprobe processes.
@MainActor
final class DownloadManager: ObservableObject {
    @Published var state: DownloadState = .idle
    @Published var binaryStatus: [String: BinaryStatus] = [:]
    @Published var showingBinaryBanner = false
    @Published var commandPreview = ""
    @Published var isInspecting = false
    @Published var conversionPendingURL: URL?
    @Published var compatibilityWarning: String?

    static let presetHeights: [Int] = [720, 1080, 1440, 2160]

    @Published var outputFolderURL: URL {
        didSet { UserDefaults.standard.set(outputFolderURL.path, forKey: "outputFolderURL") }
    }

    @Published var tvCompatibilityMode: Bool = true {
        didSet { UserDefaults.standard.set(tvCompatibilityMode, forKey: "tvCompatibilityMode") }
    }

    @Published var fastParallel: Bool = true {
        didSet { UserDefaults.standard.set(fastParallel, forKey: "fastParallel") }
    }

    private var currentProcess: Process?
    private var inspectedInfo: VideoInfo?
    private var expectedOutputURL: URL?
    private var currentTargetHeight: Int?
    private var activeOutputTemplate = ""
    private var isCancelling = false
    private var downloadStartedAt: Date?
    private let cliPATH = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

    init() {
        let savedPath = UserDefaults.standard.string(forKey: "outputFolderURL")
        if let savedPath, FileManager.default.fileExists(atPath: savedPath) {
            outputFolderURL = URL(fileURLWithPath: savedPath)
        } else {
            outputFolderURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        }
        tvCompatibilityMode = UserDefaults.standard.object(forKey: "tvCompatibilityMode") as? Bool ?? true
        fastParallel = UserDefaults.standard.object(forKey: "fastParallel") as? Bool ?? true
        checkBinaries()
    }

    func checkBinaries() {
        let binaries = ["yt-dlp", "ffmpeg", "ffprobe"]
        var statuses: [String: BinaryStatus] = [:]
        var anyMissing = false
        for binary in binaries {
            if let path = which(binary) {
                statuses[binary] = .available(path: path)
            } else {
                statuses[binary] = .missing
                anyMissing = true
            }
        }
        binaryStatus = statuses
        showingBinaryBanner = anyMissing
    }

    func inspectFormats(url: String) {
        let trimmedURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isLikelyYouTubeURL(trimmedURL) else {
            state = .inspectingFailed("Invalid YouTube URL.")
            return
        }
        guard hasAllBinaries else {
            state = .inspectingFailed("Missing CLI binaries. Install: brew install yt-dlp ffmpeg")
            return
        }

        isInspecting = true
        state = .inspecting
        updateCommandPreview("yt-dlp -J --no-playlist --no-warnings \"\(trimmedURL)\"")

        Task {
            do {
                let data = try await runProcess(
                    executable: binaryPath(for: "yt-dlp"),
                    arguments: ["-J", "--no-playlist", "--no-warnings", trimmedURL],
                    requireSuccess: true
                )
                let info = try YTDLPParser.parseVideoInfo(data)
                self.inspectedInfo = info
                self.state = .ready(info)
                self.isInspecting = false
            } catch {
                self.isInspecting = false
                self.state = .inspectingFailed(userFriendlyMessage(from: error.localizedDescription))
            }
        }
    }

    func download(
        url: String,
        targetHeight: Int?,
        tvCompatibility: Bool,
        fastParallel: Bool,
        outputURL: URL
    ) {
        guard hasAllBinaries else {
            state = .failed("Missing CLI binaries. Install: brew install yt-dlp ffmpeg")
            return
        }

        compatibilityWarning = nil
        conversionPendingURL = nil
        isCancelling = false
        downloadStartedAt = Date()
        currentTargetHeight = targetHeight

        let command = buildDownloadCommand(
            url: url.trimmingCharacters(in: .whitespacesAndNewlines),
            targetHeight: targetHeight,
            tvCompatibility: tvCompatibility,
            fastParallel: fastParallel,
            outputURL: outputURL
        )
        updateCommandPreview("yt-dlp " + command.map(shellEscape).joined(separator: " "))

        state = .downloading(phase: .downloading, progress: 0, speed: "", eta: "", size: "")

        Task {
            do {
                try await runDownloadProcess(executable: binaryPath(for: "yt-dlp"), arguments: command)
                guard let resolved = resolveDownloadedFile() else {
                    throw DownloadError.fileNotFound
                }
                expectedOutputURL = resolved
                await checkAndHandleCodec(outputURL: resolved, tvCompatibility: tvCompatibility)
            } catch is CancellationError {
                state = .cancelled
            } catch {
                if isCancelling {
                    state = .cancelled
                } else {
                    state = .failed(userFriendlyMessage(from: error.localizedDescription))
                }
            }
        }
    }

    func cancel(removePartialFiles: Bool = true) {
        isCancelling = true
        currentProcess?.terminate()
        DispatchQueue.global().asyncAfter(deadline: .now() + 1.0) { [weak self] in
            Task { @MainActor in
                self?.currentProcess?.interrupt()
            }
        }
        if removePartialFiles {
            cleanupPartialFiles()
        }
    }

    func convertForTV(outputURL: URL) async {
        state = .downloading(phase: .converting, progress: 0, speed: "", eta: "", size: "")
        let convertedURL = outputURL.deletingPathExtension().appendingPathExtension("tv.mp4")
        let bitrate = targetBitrate(for: currentTargetHeight)

        do {
            _ = try await runProcess(
                executable: binaryPath(for: "ffmpeg"),
                arguments: [
                    "-i", outputURL.path,
                    "-c:v", "h264_videotoolbox",
                    "-pix_fmt", "yuv420p",
                    "-b:v", bitrate,
                    "-c:a", "aac",
                    "-b:a", "192k",
                    "-movflags", "+faststart",
                    "-y",
                    convertedURL.path
                ],
                requireSuccess: true
            )
            try? FileManager.default.removeItem(at: outputURL)
            try FileManager.default.moveItem(at: convertedURL, to: outputURL)
            conversionPendingURL = nil
            state = .completed(url: outputURL)
        } catch {
            conversionPendingURL = nil
            state = .failed(userFriendlyMessage(from: error.localizedDescription))
        }
    }

    private var hasAllBinaries: Bool {
        ["yt-dlp", "ffmpeg", "ffprobe"].allSatisfy {
            if case .available = binaryStatus[$0] { return true }
            return false
        }
    }

    private func buildDownloadCommand(
        url: String,
        targetHeight: Int?,
        tvCompatibility: Bool,
        fastParallel: Bool,
        outputURL: URL
    ) -> [String] {
        activeOutputTemplate = outputURL.deletingPathExtension().path + ".%(ext)s"
        var args: [String] = ["-o", activeOutputTemplate, "--no-playlist", "--no-warnings", "--merge-output-format", "mp4"]

        if fastParallel {
            args += ["--concurrent-fragments", "8"]
        }

        if tvCompatibility, let height = targetHeight {
            maybeSetCompatibilityWarning(height: height)
            args += [
                "-S", "res:\(height),vcodec:h264,acodec:aac",
                "-f", "bv*[height<=\(height)][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=\(height)]+ba/b"
            ]
        } else if let height = targetHeight {
            args += [
                "-S", "res:\(height)",
                "-f", "bv*[height<=\(height)]+ba/b"
            ]
        } else {
            args += ["-f", "bv*+ba/b"]
        }
        args.append(url)
        return args
    }

    private func maybeSetCompatibilityWarning(height: Int) {
        guard let inspectedInfo else { return }
        let hasH264 = inspectedInfo.formats.contains {
            guard let formatHeight = $0.height else { return false }
            return formatHeight <= height && ($0.vcodec?.contains("avc1") == true || $0.vcodec == "h264")
        }
        if !hasH264 {
            compatibilityWarning = "H.264 may be unavailable at \(height)p. Best-effort fallback will be downloaded; you can convert for TV afterward."
        }
    }

    private func resolveDownloadedFile() -> URL? {
        let manager = FileManager.default
        if let expectedOutputURL, manager.fileExists(atPath: expectedOutputURL.path) {
            return expectedOutputURL
        }
        let directMP4 = URL(fileURLWithPath: activeOutputTemplate.replacingOccurrences(of: ".%(ext)s", with: ".mp4"))
        if manager.fileExists(atPath: directMP4.path) {
            return directMP4
        }
        return nil
    }

    private func checkAndHandleCodec(outputURL: URL, tvCompatibility: Bool) async {
        state = .downloading(phase: .checkingCodec, progress: 1.0, speed: "", eta: "", size: "")
        do {
            let codecInfo = try await probeCodec(fileURL: outputURL)
            if tvCompatibility && !codecInfo.isTVCompatible {
                conversionPendingURL = outputURL
            }
            state = .completed(url: outputURL)
        } catch {
            state = .failed(userFriendlyMessage(from: error.localizedDescription))
        }
    }

    private func probeCodec(fileURL: URL) async throws -> CodecInfo {
        let data = try await runProcess(
            executable: binaryPath(for: "ffprobe"),
            arguments: [
                "-v", "error",
                "-show_entries", "stream=codec_type,codec_name",
                "-of", "json",
                fileURL.path
            ],
            requireSuccess: true
        )
        return try YTDLPParser.parseCodecInfo(data)
    }

    private func runDownloadProcess(executable: String, arguments: [String]) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.environment = ["PATH": cliPATH]

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            let bufferState = ThreadSafeBufferState()
            let resumeFlag = ThreadSafeFlag()

            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            stderrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
                let data = handle.availableData
                guard !data.isEmpty, let self else { return }
                for line in bufferState.appendStderr(data) {
                    if let progress = YTDLPParser.parseProgress(line) {
                        Task { @MainActor in
                            self.state = .downloading(
                                phase: .downloading,
                                progress: max(0, min(1, progress.percent / 100)),
                                speed: progress.speed,
                                eta: progress.eta,
                                size: progress.size
                            )
                        }
                    } else if line.localizedCaseInsensitiveContains("Merging formats") || line.localizedCaseInsensitiveContains("fixupm3u8") {
                        Task { @MainActor in
                            self.state = .downloading(phase: .merging, progress: 1.0, speed: "", eta: "", size: "")
                        }
                    }
                }
            }

            process.terminationHandler = { process in
                stderrPipe.fileHandleForReading.readabilityHandler = nil
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                for line in bufferState.flushPendingLines() {
                    if let progress = YTDLPParser.parseProgress(line) {
                        Task { @MainActor in
                            self.state = .downloading(
                                phase: .downloading,
                                progress: max(0, min(1, progress.percent / 100)),
                                speed: progress.speed,
                                eta: progress.eta,
                                size: progress.size
                            )
                        }
                    } else if line.localizedCaseInsensitiveContains("Merging formats") || line.localizedCaseInsensitiveContains("fixupm3u8") {
                        Task { @MainActor in
                            self.state = .downloading(phase: .merging, progress: 1.0, speed: "", eta: "", size: "")
                        }
                    }
                }
                let errorOutput = bufferState.errorOutput()
                guard resumeFlag.setIfUnset() else { return }
                if process.terminationStatus == 0 {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: DownloadError.downloadFailed(errorOutput))
                }
            }

            currentProcess = process
            do {
                try process.run()
            } catch {
                guard resumeFlag.setIfUnset() else { return }
                continuation.resume(throwing: error)
            }
        }
    }

    private func runProcess(executable: String, arguments: [String], requireSuccess: Bool) async throws -> Data {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.environment = ["PATH": cliPATH]

            let outPipe = Pipe()
            let errPipe = Pipe()
            let resumeFlag = ThreadSafeFlag()
            let stdoutBuffer = ThreadSafeDataBuffer()
            let stderrBuffer = ThreadSafeDataBuffer()
            process.standardOutput = outPipe
            process.standardError = errPipe

            outPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else { return }
                stdoutBuffer.append(chunk)
            }

            errPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                guard !chunk.isEmpty else { return }
                stderrBuffer.append(chunk)
            }

            process.terminationHandler = { process in
                outPipe.fileHandleForReading.readabilityHandler = nil
                errPipe.fileHandleForReading.readabilityHandler = nil
                let outTail = outPipe.fileHandleForReading.readDataToEndOfFile()
                if !outTail.isEmpty {
                    stdoutBuffer.append(outTail)
                }
                let errTail = errPipe.fileHandleForReading.readDataToEndOfFile()
                if !errTail.isEmpty {
                    stderrBuffer.append(errTail)
                }
                let out = stdoutBuffer.snapshot()
                let err = stderrBuffer.snapshot()
                guard resumeFlag.setIfUnset() else { return }
                if requireSuccess && process.terminationStatus != 0 {
                    let errString = String(data: err, encoding: .utf8) ?? "Unknown error"
                    continuation.resume(throwing: DownloadError.downloadFailed(errString))
                } else {
                    continuation.resume(returning: out)
                }
            }

            currentProcess = process
            do {
                try process.run()
            } catch {
                guard resumeFlag.setIfUnset() else { return }
                continuation.resume(throwing: error)
            }
        }
    }

    private func which(_ binary: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "command -v \(binary) 2>/dev/null || true"]
        process.environment = ["PATH": cliPATH]

        let outPipe = Pipe()
        process.standardOutput = outPipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            let path = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return path?.isEmpty == false ? path : nil
        } catch {
            return nil
        }
    }

    private func binaryPath(for name: String) -> String {
        if case .available(let path) = binaryStatus[name] { return path }
        return name
    }

    private func updateCommandPreview(_ command: String) {
        commandPreview = command
    }

    private func shellEscape(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    private func cleanupPartialFiles() {
        guard !activeOutputTemplate.isEmpty else { return }
        let outputTemplateURL = URL(fileURLWithPath: activeOutputTemplate.replacingOccurrences(of: ".%(ext)s", with: ""))
        let dir = outputTemplateURL.deletingLastPathComponent()
        let base = outputTemplateURL.lastPathComponent
        guard !base.isEmpty else { return }
        let safePrefixes = [base + ".", base + ".f", base + ".temp", base + ".frag"]
        let start = downloadStartedAt ?? Date.distantPast
        if let files = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) {
            for file in files {
                guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey]),
                      values.isRegularFile == true else { continue }
                let name = file.lastPathComponent
                let isPartial = name == "\(base).part"
                    || name == "\(base).ytdl"
                    || name == "\(base).tmp"
                    || safePrefixes.contains(where: { name.hasPrefix($0) && (name.hasSuffix(".part") || name.hasSuffix(".ytdl") || name.hasSuffix(".tmp")) })
                guard isPartial else { continue }
                if let modified = values.contentModificationDate, modified >= start {
                    try? FileManager.default.removeItem(at: file)
                }
            }
        }
    }

    private func targetBitrate(for height: Int?) -> String {
        guard let height else { return "5000k" }
        switch height {
        case ..<1080: return "3500k"
        case 1080..<1440: return "5500k"
        case 1440..<2160: return "8500k"
        default: return "14000k"
        }
    }

    private func userFriendlyMessage(from raw: String) -> String {
        let msg = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if msg.localizedCaseInsensitiveContains("unsupported url") || msg.localizedCaseInsensitiveContains("extractor error") {
            return "Unsupported or unextractable URL. Verify it's a public YouTube video and update yt-dlp."
        }
        if msg.localizedCaseInsensitiveContains("private video") || msg.localizedCaseInsensitiveContains("this video is private") {
            return "This video is private and cannot be downloaded without access."
        }
        if msg.localizedCaseInsensitiveContains("video unavailable") || msg.localizedCaseInsensitiveContains("unavailable in your country") {
            return "Video unavailable (possibly geo-restricted or removed)."
        }
        if msg.localizedCaseInsensitiveContains("drm") || msg.localizedCaseInsensitiveContains("protected content") {
            return "This content appears DRM-protected and cannot be downloaded by yt-dlp."
        }
        if msg.localizedCaseInsensitiveContains("unable to download webpage")
            || msg.localizedCaseInsensitiveContains("timed out")
            || msg.localizedCaseInsensitiveContains("connection reset")
            || msg.localizedCaseInsensitiveContains("temporary failure in name resolution") {
            return "Network issue while reaching YouTube. Check connection and retry."
        }
        if msg.localizedCaseInsensitiveContains("sign in to confirm your age")
            || msg.localizedCaseInsensitiveContains("cookies") {
            return "This video likely needs cookies/login. Try an unrestricted URL or provide browser cookies to yt-dlp."
        }
        if msg.localizedCaseInsensitiveContains("429")
            || msg.localizedCaseInsensitiveContains("too many requests") {
            return "Rate-limited by YouTube. Wait and retry, or use cookies."
        }
        if msg.localizedCaseInsensitiveContains("javascript")
            || msg.localizedCaseInsensitiveContains("n_s parameter") {
            return "yt-dlp extraction issue (JS/runtime signature step). Update yt-dlp and retry."
        }
        if msg.localizedCaseInsensitiveContains("ffmpeg is not installed") {
            return "ffmpeg not found. Install with: brew install ffmpeg"
        }
        return msg.isEmpty ? "Unknown command failure." : msg
    }

    private func isLikelyYouTubeURL(_ value: String) -> Bool {
        guard let url = URL(string: value), let host = url.host?.lowercased() else { return false }
        return host.contains("youtube.com") || host.contains("youtu.be")
    }

    nonisolated fileprivate static func extractLines(from buffer: inout String, flushRemainder: Bool = false) -> [String] {
        var lines: [String] = []
        while let range = buffer.rangeOfCharacter(from: CharacterSet(charactersIn: "\n\r")) {
            let line = String(buffer[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty {
                lines.append(line)
            }
            buffer.removeSubrange(..<range.upperBound)
        }
        if flushRemainder {
            let remainder = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            if !remainder.isEmpty {
                lines.append(remainder)
            }
            buffer.removeAll(keepingCapacity: false)
        }
        return lines
    }
}

enum DownloadError: LocalizedError, Equatable {
    case downloadFailed(String)
    case fileNotFound

    var errorDescription: String? {
        switch self {
        case .downloadFailed(let msg): return "Download failed: \(msg)"
        case .fileNotFound: return "Downloaded file not found."
        }
    }
}

extension String {
    func sanitizedFileName() -> String {
        let ascii = folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let cleaned = ascii
            .replacingOccurrences(of: "[^a-zA-Z0-9._\\- ]+", with: "_", options: .regularExpression)
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "__+", with: "_", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return cleaned.isEmpty ? "video" : cleaned
    }
}
