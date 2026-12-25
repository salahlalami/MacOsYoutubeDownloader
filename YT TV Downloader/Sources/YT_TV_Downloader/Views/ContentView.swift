import SwiftUI

struct DownloadTabView: View {
    @ObservedObject var history: HistoryStore
    var onTitleChange: (String) -> Void = { _ in }
    @StateObject private var manager = DownloadManager()
    @State private var urlText = ""
    @State private var videoInfo: VideoInfo?
    @State private var inspectionError: String?
    @State private var selectedHeight: Int? = 720
    @State private var showingFolderPicker = false
    @State private var commandPreviewExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            if manager.showingBinaryBanner {
                binaryBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerSection
                    urlSection

                    if let info = videoInfo {
                        videoInfoSection(info)
                        heightSelectionSection(for: info)
                    }

                    if let warning = manager.compatibilityWarning {
                        infoBanner(warning, color: .orange)
                    }
                    if let inspectionError {
                        errorBanner(inspectionError)
                    }

                    togglesSection
                    outputFolderSection
                    actionButtonSection

                    if case .downloading(let phase, let progress, let speed, let eta, let size) = manager.state {
                        progressSection(phase: phase, progress: progress, speed: speed, eta: eta, size: size)
                    }

                    if case .completed(let url) = manager.state {
                        completionSection(url: url, conversionPending: manager.conversionPendingURL == url)
                    }
                    if case .failed(let error) = manager.state {
                        errorBanner(error)
                    }
                    if case .cancelled = manager.state {
                        infoBanner("Download cancelled.", color: .secondary)
                    }

                    Spacer(minLength: 20)
                }
                .padding(20)
                .frame(minWidth: 580, alignment: .leading)
            }
            commandPreviewSection
        }
        .frame(minWidth: 580, minHeight: 560)
        .onAppear {
            // Defer so published changes don't land inside SwiftUI's launch-time update.
            DispatchQueue.main.async { manager.checkBinaries() }
        }
        .onChange(of: manager.state, perform: handleStateChange)
        .sheet(isPresented: $showingFolderPicker) {
            FolderPickerView(selectedURL: $manager.outputFolderURL)
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("YT TV Downloader")
                .font(.system(size: 22, weight: .bold))
            Text("YouTube → TV-compatible MP4 (H.264 + AAC)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var urlSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                TextField("Paste a YouTube URL…", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                Button(action: pasteURL) { Label("Paste", systemImage: "clipboard") }
                    .buttonStyle(.bordered)
                Button(action: checkFormats) { Label("Check Formats", systemImage: "magnifyingglass") }
                    .buttonStyle(.borderedProminent)
                    .disabled(urlText.isEmpty || manager.isInspecting)
            }
            if manager.isInspecting {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.7)
                    Text("Inspecting formats…").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func videoInfoSection(_ info: VideoInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if let thumbnailURL = info.thumbnail, let url = URL(string: thumbnailURL) {
                    AsyncImage(url: url) { image in
                        image.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.15))
                    }
                    .frame(width: 120, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(info.title).font(.headline).lineLimit(2)
                    Label("\(Int.formatDuration(info.duration))", systemImage: "clock")
                        .font(.caption).foregroundStyle(.secondary)
                    if let approx = info.approximateFilesize {
                        Label("~\(approx.byteCount)", systemImage: "arrow.down.circle")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            Divider()
        }
    }

    private func heightSelectionSection(for info: VideoInfo) -> some View {
        let detected = info.detectedHeights
        let secondary = detected.filter { !Set(DownloadManager.presetHeights).contains($0) }.sorted()

        return VStack(alignment: .leading, spacing: 10) {
            Text("Target Resolution").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Text("YouTube presets").font(.caption2.weight(.bold)).foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(DownloadManager.presetHeights, id: \.self) { height in
                    ResolutionChip(
                        height: height,
                        isAvailable: detected.contains(height),
                        isSelected: selectedHeight == height,
                        action: { selectedHeight = height }
                    )
                }
            }

            if !secondary.isEmpty {
                Text("Other detected").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 8)], alignment: .leading, spacing: 8) {
                    ForEach(secondary, id: \.self) { height in
                        ResolutionChip(
                            height: height,
                            isAvailable: true,
                            isSelected: selectedHeight == height,
                            action: { selectedHeight = height }
                        )
                    }
                }
            }
        }
    }

    private var togglesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Options").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            Toggle("TV Compatibility Mode (H.264 + AAC)", isOn: $manager.tvCompatibilityMode).toggleStyle(.checkbox)
            Toggle("Fast Parallel Download (8 fragments)", isOn: $manager.fastParallel).toggleStyle(.checkbox)
        }
    }

    private var outputFolderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Output Folder").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
                Button(action: { showingFolderPicker = true }) { Label("Choose…", systemImage: "folder") }
                    .buttonStyle(.bordered)
                Button(action: revealInFinder) { Label("Reveal", systemImage: "folder.open") }
                    .buttonStyle(.bordered)
            }
            Text(manager.outputFolderURL.path)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var actionButtonSection: some View {
        if case .downloading = manager.state {
            return AnyView(
                Button(action: { manager.cancel(removePartialFiles: true) }) {
                    HStack { Image(systemName: "stop.fill"); Text("Cancel Download") }
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            )
        }

        return AnyView(
            Button(action: startDownload) {
                HStack { Image(systemName: "arrow.down.circle.fill"); Text("Download MP4") }
            }
            .buttonStyle(.borderedProminent)
            .disabled(videoInfo == nil || urlText.isEmpty || manager.isInspecting)
        )
    }

    private func progressSection(phase: TaskPhase, progress: Double, speed: String, eta: String, size: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(phase.rawValue).font(.subheadline.weight(.medium))
                Spacer()
                if !speed.isEmpty || !eta.isEmpty || !size.isEmpty {
                    Text(progressDetailText(progress: progress, speed: speed, eta: eta, size: size))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            ProgressView(value: progress).progressViewStyle(.linear)
        }
    }

    private func completionSection(url: URL, conversionPending: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                Text("Download complete!").font(.headline)
                Spacer()
            }
            HStack(spacing: 8) {
                Button(action: { revealFile(url) }) { Label("Reveal in Finder", systemImage: "folder.open") }
                    .buttonStyle(.bordered)
                Button(action: { copyPath(url) }) { Label("Copy Path", systemImage: "doc.on.doc") }
                    .buttonStyle(.bordered)
                if conversionPending {
                    Button(action: convertForTV) { Label("Convert for TV", systemImage: "video.circle") }
                        .buttonStyle(.borderedProminent)
                        .tint(.green)
                }
            }
        }
    }

    private var commandPreviewSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { commandPreviewExpanded.toggle() }) {
                HStack {
                    Image(systemName: commandPreviewExpanded ? "chevron.down" : "chevron.right")
                    Text("Command Preview").font(.caption.weight(.semibold))
                    Spacer()
                    Text("copyable").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(NSColor.controlBackgroundColor))

            if commandPreviewExpanded {
                VStack(alignment: .leading, spacing: 6) {
                    Text(manager.commandPreview.isEmpty ? "No command yet." : manager.commandPreview)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color(NSColor.textBackgroundColor))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Button(action: copyCommand) { Label("Copy Command", systemImage: "doc.on.doc") }
                        .buttonStyle(.plain)
                        .font(.caption)
                        .disabled(manager.commandPreview.isEmpty)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
    }

    private var binaryBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text("Missing CLI binaries").font(.subheadline.weight(.semibold))
                Spacer()
                Button("Re-check", action: manager.checkBinaries).font(.caption).buttonStyle(.borderless)
            }
            Text("yt-dlp, ffmpeg, and/or ffprobe not found. Install them with Homebrew:")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                Text("brew install yt-dlp ffmpeg")
                    .font(.system(size: 11, design: .monospaced))
                    .padding(6)
                    .background(Color(NSColor.textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                Button(action: copyBrewCommand) { Label("Copy Command", systemImage: "doc.on.doc") }
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
        }
        .padding(12)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 4)
    }

    private func handleStateChange(_ newState: DownloadState) {
        switch newState {
        case .ready(let info):
            videoInfo = info
            inspectionError = nil
            onTitleChange(info.title)
            if !info.detectedHeights.contains(selectedHeight ?? 720) {
                selectedHeight = DownloadManager.presetHeights.first(where: { info.detectedHeights.contains($0) }) ?? info.detectedHeights.first
            }
        case .completed(let url):
            history.add(HistoryItem(
                title: videoInfo?.title ?? url.deletingPathExtension().lastPathComponent,
                sourceURL: urlText,
                filePath: url.path,
                height: selectedHeight,
                date: Date()
            ))
        case .inspectingFailed(let error):
            inspectionError = error
            videoInfo = nil
        default:
            break
        }
    }

    private func pasteURL() { urlText = NSPasteboard.general.string(forType: .string) ?? "" }

    private func checkFormats() {
        inspectionError = nil
        videoInfo = nil
        manager.inspectFormats(url: urlText)
    }

    private func startDownload() {
        guard let info = videoInfo else { return }
        let safeTitle = info.title.sanitizedFileName() + "_TV"
        let outputURL = manager.outputFolderURL.appendingPathComponent("\(safeTitle).mp4")
        manager.download(
            url: urlText,
            targetHeight: selectedHeight,
            tvCompatibility: manager.tvCompatibilityMode,
            fastParallel: manager.fastParallel,
            outputURL: outputURL
        )
    }

    private func revealInFinder() { NSWorkspace.shared.activateFileViewerSelecting([manager.outputFolderURL]) }
    private func revealFile(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    private func copyPath(_ url: URL) { NSPasteboard.general.setString(url.path, forType: .string) }
    private func copyCommand() { NSPasteboard.general.setString(manager.commandPreview, forType: .string) }
    private func copyBrewCommand() { NSPasteboard.general.setString("brew install yt-dlp ffmpeg", forType: .string) }

    private func progressDetailText(progress: Double, speed: String, eta: String, size: String) -> String {
        let percent = Int(progress * 100)
        var details = "\(percent)%"
        if !size.isEmpty { details += " • \(size)" }
        if !speed.isEmpty { details += " • \(speed)" }
        if !eta.isEmpty { details += " • ETA \(eta)" }
        return details
    }

    private func convertForTV() {
        guard let url = manager.conversionPendingURL else { return }
        Task { await manager.convertForTV(outputURL: url) }
    }

    private func infoBanner(_ message: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle").foregroundStyle(color)
            Text(message).font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(8)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red)
            Text(message).font(.caption).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(8)
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct ResolutionChip: View {
    let height: Int
    let isAvailable: Bool
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("\(height)p")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(chipBackground)
                .foregroundStyle(chipForeground)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .opacity(isAvailable ? 1 : 0.5)
    }

    private var chipBackground: Color {
        if isSelected { return .accentColor }
        if isAvailable { return Color(NSColor.controlBackgroundColor) }
        return Color.secondary.opacity(0.15)
    }

    private var chipForeground: Color { isSelected ? .white : (isAvailable ? .primary : .secondary) }
}

struct FolderPickerView: View {
    @Binding var selectedURL: URL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            Text("Choose Output Folder").font(.headline).padding()
            Button(action: pickFolder) { Label("Choose Folder…", systemImage: "folder") }
                .buttonStyle(.borderedProminent)
                .padding()
        }
        .frame(width: 300, height: 200)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url { selectedURL = url }
        dismiss()
    }
}

// MARK: - Tabs & History

struct DownloadTab: Identifiable {
    let id = UUID()
    var title = "New Download"
}

struct ContentView: View {
    @StateObject private var history = HistoryStore()
    @State private var tabs = [DownloadTab()]
    @State private var selectedID: UUID?
    @State private var showingHistory = false

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Divider()
            ZStack {
                // All tabs stay alive so their downloads keep running in parallel.
                ForEach(tabs) { tab in
                    DownloadTabView(history: history, onTitleChange: { title in
                        if let i = tabs.firstIndex(where: { $0.id == tab.id }) { tabs[i].title = title }
                    })
                    .opacity(currentID == tab.id ? 1 : 0)
                    .allowsHitTesting(currentID == tab.id)
                }
            }
        }
        .sheet(isPresented: $showingHistory) { HistoryView(history: history) }
    }

    private var currentID: UUID { selectedID ?? tabs[0].id }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(tabs) { tab in
                        HStack(spacing: 6) {
                            Text(tab.title).lineLimit(1).frame(maxWidth: 160)
                            if tabs.count > 1 {
                                Button(action: { closeTab(tab) }) { Image(systemName: "xmark").font(.caption2) }
                                    .buttonStyle(.plain)
                            }
                        }
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(currentID == tab.id ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .onTapGesture { selectedID = tab.id }
                    }
                }
            }
            Button(action: addTab) { Image(systemName: "plus") }
                .buttonStyle(.borderless)
                .keyboardShortcut("t", modifiers: .command)
                .help("New download tab")
            Button(action: { showingHistory = true }) { Label("History", systemImage: "clock.arrow.circlepath") }
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func addTab() {
        let tab = DownloadTab()
        tabs.append(tab)
        selectedID = tab.id
    }

    private func closeTab(_ tab: DownloadTab) {
        guard tabs.count > 1, let i = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        let wasCurrent = currentID == tab.id
        tabs.remove(at: i)
        if wasCurrent { selectedID = tabs[min(i, tabs.count - 1)].id }
    }
}

struct HistoryView: View {
    @ObservedObject var history: HistoryStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Download History").font(.headline)
                Spacer()
                Button("Clear All") { history.clear() }.disabled(history.items.isEmpty)
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(12)
            Divider()
            if history.items.isEmpty {
                Text("No downloads yet.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(history.items) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).lineLimit(1)
                            Text("\(item.height.map { "\($0)p • " } ?? "")\(item.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                            Text(item.filePath).font(.caption2).foregroundStyle(.secondary)
                                .lineLimit(1).truncationMode(.middle)
                        }
                        Spacer()
                        Button(action: { reveal(item) }) { Image(systemName: "folder") }
                            .buttonStyle(.borderless).help("Reveal in Finder")
                        Button(action: { NSPasteboard.general.setString(item.sourceURL, forType: .string) }) {
                            Image(systemName: "link")
                        }.buttonStyle(.borderless).help("Copy video URL")
                        Button(action: { history.remove(item) }) { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help("Remove")
                    }
                }
            }
        }
        .frame(width: 560, height: 420)
    }

    private func reveal(_ item: HistoryItem) {
        let url = URL(fileURLWithPath: item.filePath)
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([url.deletingLastPathComponent()])
        }
    }
}
