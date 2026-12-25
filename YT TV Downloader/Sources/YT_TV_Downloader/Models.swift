import Foundation

// MARK: - Models

/// Information about a YouTube video parsed from `yt-dlp -J`.
struct VideoInfo: Codable, Equatable {
    let title: String
    let duration: Double?
    let thumbnail: String?
    let formats: [Format]
    let id: String?
    let webpageURL: String?
    
    enum CodingKeys: String, CodingKey {
        case title, duration, thumbnail, formats, id
        case webpageURL = "webpage_url"
    }
    
    /// Unique sorted heights detected across formats (descending).
    var detectedHeights: [Int] {
        let heights = formats.compactMap { $0.height }.uniqued()
        return heights.sorted(by: >)
    }
    
    /// Approximate total filesize in bytes (best guess from formats).
    var approximateFilesize: Int64? {
        formats.compactMap { $0.filesize ?? $0.filesizeApprox }.max()
    }
}

/// A single format entry from yt-dlp's JSON output.
struct Format: Codable, Equatable {
    let formatID: String?
    let ext: String?
    let height: Int?
    let width: Int?
    let vcodec: String?
    let acodec: String?
    let filesize: Int64?
    let filesizeApprox: Int64?
    let tbr: Double?        // total bitrate
    let vbr: Double?        // video bitrate
    let abr: Double?        // audio bitrate
    let fps: Double?
    let note: String?
    
    enum CodingKeys: String, CodingKey {
        case formatID = "format_id"
        case ext, height, width, vcodec, acodec
        case filesize
        case filesizeApprox = "filesize_approx"
        case tbr, vbr, abr, fps, note
    }
}

/// Result of a codec inspection via ffprobe.
struct CodecInfo: Equatable {
    let videoCodec: String?
    let audioCodec: String?
    var isTVCompatible: Bool {
        videoCodec == "h264" && audioCodec == "aac"
    }
}

/// Current phase of a download/inspection task.
enum TaskPhase: String, CaseIterable, Sendable {
    case idle = "Idle"
    case inspecting = "Inspecting..."
    case downloading = "Downloading..."
    case merging = "Merging..."
    case checkingCodec = "Checking codec..."
    case converting = "Converting for TV..."
    case done = "Done!"
    case error = "Error"
}

/// Overall state of the download manager.
enum DownloadState: Equatable {
    case idle
    case inspecting
    case inspectingFailed(String)
    case ready(VideoInfo)
    case downloading(phase: TaskPhase, progress: Double, speed: String, eta: String, size: String)
    case completed(url: URL)
    case failed(String)
    case cancelled
}

/// A single download job.
struct DownloadJob: Identifiable, Equatable {
    let id = UUID()
    let url: String
    let outputURL: URL
    let targetHeight: Int?
    let tvCompatibility: Bool
    let fastParallel: Bool
    var state: DownloadState = .idle
}

/// User-facing binary availability.
enum BinaryStatus: Equatable {
    case available(path: String)
    case missing
}

// MARK: - Helpers

extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}

extension Int {
    /// Formats seconds into a human-readable duration (HH:MM:SS or MM:SS).
    static func formatDuration(_ seconds: Double?) -> String {
        guard let seconds = seconds, seconds > 0 else { return "--:--" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }
}

extension Int64 {
    /// Human-readable byte count.
    var byteCount: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: self)
    }
}

// MARK: - History

struct HistoryItem: Identifiable, Codable, Equatable {
    var id = UUID()
    let title: String
    let sourceURL: String
    let filePath: String
    let height: Int?
    let date: Date
}

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [HistoryItem] = []
    private let key = "downloadHistory"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            items = decoded
        }
    }

    func add(_ item: HistoryItem) {
        // A re-conversion reports the same output file; keep a single entry per path.
        items.removeAll { $0.filePath == item.filePath }
        items.insert(item, at: 0)
        save()
    }

    func remove(_ item: HistoryItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items = []
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) { UserDefaults.standard.set(data, forKey: key) }
    }
}
