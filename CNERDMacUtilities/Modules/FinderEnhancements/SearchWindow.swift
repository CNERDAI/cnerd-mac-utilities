import AppKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// The small search window opened from Finder's right-click menu on the taskbar.
///
/// Type, and the apps that fit show at once, with files and folders from Spotlight below them.
/// Return opens the chosen line, Command-Return shows it in Finder, Escape closes the window.
/// Clicking anywhere else closes it too. Nothing is read from disk except folder listings of the
/// app folders, and Spotlight's own index for files.
@MainActor
@Observable
final class SearchController {
    var query = "" {
        didSet {
            guard query != oldValue else { return }
            updateResults()
            scheduleFileSearch()
        }
    }

    private(set) var results: [SearchItem] = []
    var selection = 0
    private(set) var isVisible = false

    static let appLimit = 8
    static let fileLimit = 8
    /// Files are looked for once at least this many letters were typed.
    static let fileSearchMinimum = 2

    @ObservationIgnored private var apps: [SearchItem] = []
    @ObservationIgnored private var files: [SearchItem] = []
    @ObservationIgnored private var panel: SearchPanel?
    @ObservationIgnored private var resignObserver: NSObjectProtocol?
    @ObservationIgnored private var fileQuery: NSMetadataQuery?
    @ObservationIgnored private var fileQueryObserver: NSObjectProtocol?
    @ObservationIgnored private var fileSearchDelay: Timer?
    @ObservationIgnored private var icons: [String: NSImage] = [:]

    // MARK: - Window

    /// Opens the window on the display the pointer is on, or brings it back if it is open.
    func show() {
        if let panel, panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
            return
        }
        query = ""
        results = []
        selection = 0
        loadApps()

        let panel = SearchPanel()
        let container = NSView(frame: NSRect(origin: .zero, size: SearchPanel.size))
        // The SwiftUI view goes inside a plain content view, never as the content view itself,
        // so it cannot resize the window in the middle of AppKit's layout. See docs/FEASIBILITY.md.
        let hosting = NSHostingView(rootView: SearchView(controller: self))
        hosting.sizingOptions = []
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)
        panel.contentView = container
        panel.setFrameOrigin(Self.origin(for: SearchPanel.size))
        resignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: panel, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
        self.panel = panel
        isVisible = true
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        stopFileSearch()
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        panel?.orderOut(nil)
        panel = nil
        isVisible = false
    }

    /// Centered across, a fifth of the way down the display the pointer is on, like Spotlight.
    private static func origin(for size: NSSize) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        let area = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(
            x: area.midX - size.width / 2,
            y: area.maxY - area.height * 0.2 - size.height
        )
    }

    // MARK: - Keys

    func moveSelection(_ step: Int) {
        guard !results.isEmpty else { return }
        selection = min(max(selection + step, 0), results.count - 1)
    }

    /// Opens the chosen line, or shows it in Finder.
    func openSelection(revealing: Bool) {
        guard results.indices.contains(selection) else { return }
        open(results[selection], revealing: revealing)
    }

    func open(_ item: SearchItem, revealing: Bool = false) {
        close()
        if revealing {
            NSWorkspace.shared.activateFileViewerSelecting([item.url])
        } else if item.kind == .app {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: item.url, configuration: configuration, completionHandler: nil)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    // MARK: - Results

    /// The picture for a line. Apps show their own icon. Files and folders show the picture of
    /// their type, so the file itself is never opened to draw it.
    func icon(for item: SearchItem) -> NSImage {
        if let cached = icons[item.id] { return cached }
        let image: NSImage
        switch item.kind {
        case .app:
            image = NSWorkspace.shared.icon(forFile: item.url.path(percentEncoded: false))
        case .folder:
            image = NSWorkspace.shared.icon(for: .folder)
        case .file:
            let type = item.contentType.flatMap { UTType($0) }
                ?? UTType(filenameExtension: item.url.pathExtension) ?? .data
            image = NSWorkspace.shared.icon(for: type)
        }
        icons[item.id] = image
        return image
    }

    private func loadApps() {
        Task { [weak self] in
            let catalog = await Task.detached(priority: .userInitiated) { SearchRanking.appCatalog() }.value
            guard let self else { return }
            self.apps = catalog
            self.updateResults(keepingSelection: true)
        }
    }

    /// - Parameter keepingSelection: True when only the files changed, so the line that was
    ///   chosen stays chosen. New typing starts at the top again.
    private func updateResults(keepingSelection: Bool = false) {
        let previous = keepingSelection && results.indices.contains(selection) ? results[selection].id : nil
        let combined = SearchRanking.rank(apps, query: query, limit: Self.appLimit)
            + SearchRanking.rank(files, query: query, limit: Self.fileLimit)
        results = combined
        selection = previous.flatMap { id in combined.firstIndex { $0.id == id } } ?? 0
    }

    // MARK: - Files, from Spotlight

    private func scheduleFileSearch() {
        fileSearchDelay?.invalidate()
        // Files found for the last letters stay while they still fit, until Spotlight answers.
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed.count >= Self.fileSearchMinimum else {
            stopFileSearch()
            files = []
            updateResults()
            return
        }
        // Waits for a short pause in typing, so Spotlight is not asked on every key.
        let timer = Timer(timeInterval: 0.18, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.startFileSearch(typed) }
        }
        RunLoop.main.add(timer, forMode: .common)
        fileSearchDelay = timer
    }

    private func startFileSearch(_ typed: String) {
        stopFileSearch()
        let search = NSMetadataQuery()
        // The person's own files. Apps come from the app folders above.
        search.searchScopes = [NSMetadataQueryUserHomeScope]
        search.predicate = NSPredicate(
            format: "%K LIKE[cd] %@ AND %K != %@",
            NSMetadataItemFSNameKey, "*\(Self.escapedForLike(typed))*",
            NSMetadataItemContentTypeKey, UTType.applicationBundle.identifier
        )
        search.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemLastUsedDateKey as String, ascending: false)]
        fileQueryObserver = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering, object: search, queue: .main
        ) { [weak self, searchID = ObjectIdentifier(search)] _ in
            MainActor.assumeIsolated { self?.finishFileSearch(searchID, typed: typed) }
        }
        fileQuery = search
        search.start()
    }

    private func finishFileSearch(_ searchID: ObjectIdentifier, typed: String) {
        guard let search = fileQuery, ObjectIdentifier(search) == searchID,
              typed == query.trimmingCharacters(in: .whitespacesAndNewlines)
        else { return }
        search.disableUpdates()
        var found: [SearchItem] = []
        let count = min(search.resultCount, 200)
        for index in 0..<count {
            guard let item = search.result(at: index) as? NSMetadataItem,
                  let path = item.value(forAttribute: NSMetadataItemPathKey) as? String
            else { continue }
            // Library and hidden folders hold app data, not the person's files.
            if path.contains("/Library/") || path.contains("/.") { continue }
            let type = item.value(forAttribute: NSMetadataItemContentTypeKey) as? String
            let isFolder = type == UTType.folder.identifier
            let name = item.value(forAttribute: NSMetadataItemDisplayNameKey) as? String
                ?? (path as NSString).lastPathComponent
            found.append(SearchItem(url: URL(fileURLWithPath: path), name: name, kind: isFolder ? .folder : .file, contentType: type))
        }
        stopFileSearch()
        files = found
        updateResults(keepingSelection: true)
    }

    private func stopFileSearch() {
        fileSearchDelay?.invalidate()
        fileSearchDelay = nil
        fileQuery?.stop()
        fileQuery = nil
        if let fileQueryObserver { NotificationCenter.default.removeObserver(fileQueryObserver) }
        fileQueryObserver = nil
    }

    /// Spotlight's LIKE treats * and ? as wildcards. Typed ones are searched for as they are.
    nonisolated static func escapedForLike(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "*", with: "\\*")
            .replacingOccurrences(of: "?", with: "\\?")
    }
}

/// A window with no title bar that can take the keyboard without bringing this app forward,
/// so the app that was in front stays in front behind it.
final class SearchPanel: NSPanel {
    static let size = NSSize(width: 620, height: 440)

    init() {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .modalPanel
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

struct SearchView: View {
    @Bindable var controller: SearchController
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Search apps, files, and folders", text: $controller.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22))
                    .focused($isTyping)
                    .onKeyPress(.upArrow) { controller.moveSelection(-1); return .handled }
                    .onKeyPress(.downArrow) { controller.moveSelection(1); return .handled }
                    .onKeyPress(.escape) { controller.close(); return .handled }
                    .onKeyPress(.return, phases: .down) { press in
                        controller.openSelection(revealing: press.modifiers.contains(.command))
                        return .handled
                    }
                    .accessibilityLabel("Search")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Divider()

            if controller.results.isEmpty {
                Spacer()
                Text(controller.query.isEmpty ? "Type the name of an app, a file, or a folder." : "Nothing found.")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(controller.results.enumerated()), id: \.element.id) { index, item in
                                SearchRow(item: item, icon: controller.icon(for: item), isSelected: index == controller.selection)
                                    .id(item.id)
                                    .contentShape(Rectangle())
                                    .onTapGesture { controller.open(item) }
                                    .onHover { inside in if inside { controller.selection = index } }
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: controller.selection) { _, index in
                        guard controller.results.indices.contains(index) else { return }
                        proxy.scrollTo(controller.results[index].id)
                    }
                }
            }

            Divider()
            Text("Return opens   ·   Command-Return shows in Finder   ·   Esc closes")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.vertical, 7)
        }
        .frame(width: SearchPanel.size.width, height: SearchPanel.size.height)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
        .onAppear { isTyping = true }
    }
}

private struct SearchRow: View {
    let item: SearchItem
    let icon: NSImage
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text(item.kind == .app ? "App" : item.location)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .white.opacity(0.85) : .secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(isSelected ? .white : .primary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isSelected ? Color.accentColor : .clear, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
