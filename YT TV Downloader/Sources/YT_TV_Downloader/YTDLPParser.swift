import Foundation

/// Parses `yt-dlp -J` JSON output into strongly-typed models.
enum YTDLPParser {
    /// Parse the full JSON dump from `yt-dlp -J`.
    static func parseVideoInfo(_ jsonData: Data) throws -> VideoInfo {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        let info = try decoder.decode(VideoInfo.self, from: jsonData)
        return info
    }
    
    /// Extract unique heights from a VideoInfo, sorted descending.
    static func detectedHeights(from info: VideoInfo) -> [Int] {
        info.detectedHeights
    }
    
    /// Parse ffprobe JSON output (selecting streams) into CodecInfo.
    static func parseCodecInfo(_ jsonData: Data) throws -> CodecInfo {
        struct Stream: Codable {
            let codecType: String?
            let codecName: String?
            enum CodingKeys: String, CodingKey {
                case codecType = "codec_type"
                case codecName = "codec_name"
            }
        }
        struct FFProbeResult: Codable {
            let streams: [Stream]
        }
        let result = try JSONDecoder().decode(FFProbeResult.self, from: jsonData)
        let videoCodec = result.streams.first(where: { $0.codecType == "video" })?.codecName
        let audioCodec = result.streams.first(where: { $0.codecType == "audio" })?.codecName
        return CodecInfo(videoCodec: videoCodec, audioCodec: audioCodec)
    }
    
    /// Parse a progress line from yt-dlp stdout into (percent, speed, eta).
    /// yt-dlp emits lines like: `[download]  45.2% of 123.45MiB at 1.23MiB/s ETA 0:10`
    static func parseProgress(_ line: String) -> (percent: Double, speed: String, eta: String, size: String)? {
        let nsLine = line as NSString
        let fullRange = NSRange(location: 0, length: nsLine.length)

        guard let percentRegex = try? NSRegularExpression(pattern: "^\\[download\\]\\s+([0-9]{1,3}(?:\\.[0-9]+)?)%"),
              let percentMatch = percentRegex.firstMatch(in: line, range: fullRange),
              percentMatch.range.location != NSNotFound else {
            return nil
        }

        let percentString = nsLine.substring(with: percentMatch.range(at: 1))
        guard let parsedPercent = Double(percentString) else { return nil }
        let percent = max(0, min(100, parsedPercent))

        var speed = ""
        if let speedRegex = try? NSRegularExpression(pattern: "\\sat\\s+([0-9.]+(?:[KMGT]?i?B/s|B/s)|Unknown\\sB/s)"),
           let speedMatch = speedRegex.firstMatch(in: line, range: fullRange),
           speedMatch.range.location != NSNotFound {
            speed = nsLine.substring(with: speedMatch.range(at: 1))
        }

        var eta = ""
        if let etaRegex = try? NSRegularExpression(pattern: "\\sETA\\s+([^\\s]+)"),
           let etaMatch = etaRegex.firstMatch(in: line, range: fullRange),
           etaMatch.range.location != NSNotFound {
            eta = nsLine.substring(with: etaMatch.range(at: 1))
        }

        var size = ""
        if let sizeRegex = try? NSRegularExpression(pattern: "\\sof\\s+~?\\s*([0-9][^\\s]*)"),
           let sizeMatch = sizeRegex.firstMatch(in: line, range: fullRange),
           sizeMatch.range.location != NSNotFound {
            size = nsLine.substring(with: sizeMatch.range(at: 1))
        }

        return (percent, speed, eta, size)
    }
}