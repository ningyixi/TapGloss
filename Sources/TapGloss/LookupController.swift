import AppKit
import Carbon.HIToolbox
import GlossCore
import Translation

@MainActor
final class LookupController {
    private let dictionary: OfflineDictionary?
    private let options: Preferences
    let panel = DefinitionPanel()
    private var pending: Task<Void, Never>?
    private var loadingHint: Task<Void, Never>?
    private var mouseMonitor: Any?
    private var localMonitor: Any?
    private var dismissMonitor: Any?

    init(options: Preferences, url: URL?) {
        self.options = options
        dictionary = url.flatMap { try? OfflineDictionary(url: $0) }
        panel.onExpiry = { [weak self] in self?.cancel() }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown, .scrollWheel]) {
            [weak self] event in
            if let self, event.window !== self.panel { self.cancel() }
            return event
        }
    }

    func updateMonitoring() {
        cancel()
        if let mouseMonitor {
            NSEvent.removeMonitor(mouseMonitor)
            self.mouseMonitor = nil
        }
        guard options.trusted, options.enabled else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseUp, .scrollWheel]
        ) { [weak self] event in
            guard let self else { return }
            if event.type != .leftMouseUp {
                if self.pending != nil || self.panel.isVisible { self.cancel() }
                return
            }
            guard event.clickCount == 2,
                  event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty,
                  let app = NSWorkspace.shared.frontmostApplication,
                  self.options.allows(app.bundleIdentifier), !IsSecureEventInputEnabled(),
                  let height = NSScreen.screens.first?.frame.height else { return }
            let point = event.cgEvent?.location ?? PopupLayout.flipped(NSEvent.mouseLocation, mainHeight: height)
            self.start(pid: app.processIdentifier, quartz: point, primaryHeight: height)
        }
    }

    private func start(pid: pid_t, quartz point: CGPoint, primaryHeight: CGFloat) {
        cancel()
        guard AXIsProcessTrusted() else {
            options.refresh()
            return
        }
        let anchor = PopupLayout.flipped(point, mainHeight: primaryHeight)
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(anchor) }) else { return }
        let rect = PopupLayout.flipped(screen.frame, mainHeight: primaryHeight)
        pending = Task {
            // Let the source publish its selection without making slow apps block the main thread.
            for delay in [12, 52, 110] {
                try? await Task.sleep(for: .milliseconds(delay))
                guard current(pid) else { return }
                let result = await Task.detached(priority: .userInitiated) {
                    SelectionReader.read(pid: pid, point: point)
                }.value
                guard current(pid) else { return }
                switch result {
                case .ignore: return
                case .retry: continue
                case .selected(let text):
                    await translate(text, at: anchor)
                    return
                case .unavailable:
                    if delay == 12 { continue }
                    guard options.visualEnabled,
                          let text = await VisualReader.word(at: point, screen: rect),
                          options.visualEnabled, current(pid) else { return }
                    await translate(text, at: anchor)
                    return
                }
            }
        }
    }

    private func current(_ pid: pid_t) -> Bool {
        !Task.isCancelled && !IsSecureEventInputEnabled() && options.enabled &&
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }

    func trySample(_ text: String, at point: CGPoint) {
        cancel()
        pending = Task { await translate(text, at: point) }
    }

    private func translate(_ selected: String, at point: CGPoint) async {
        guard !Task.isCancelled, let word = EnglishWord.clean(selected) else { return }
        // Only while looking up or displaying a word. No key value is inspected.
        if options.trusted {
            dismissMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] _ in self?.cancel() }
        }
        if let gloss = dictionary?.lookup(word) {
            panel.show(word, gloss: gloss, at: point)
            return
        }
        let loading = Task {
            do { try await Task.sleep(for: .milliseconds(140)) } catch { return }
            panel.show(word, gloss: nil, at: point, loading: true)
        }
        loadingHint = loading
        let gloss = await Self.systemTranslation(word)
        loading.cancel()
        guard !Task.isCancelled else { return }
        panel.show(word, gloss: gloss, at: point)
    }

    static func systemTranslation(_ word: String) async -> Gloss? {
        guard #available(macOS 26, *) else { return nil }
        let session = TranslationSession(installedSource: .init(identifier: "en-US"),
                                         target: .init(identifier: "zh-Hans"))
        guard await session.isReady, !Task.isCancelled,
              let response = try? await session.translate(word),
              response.targetText.range(of: #"\p{Han}"#, options: .regularExpression) != nil else { return nil }
        return Gloss(headword: word, meaning: response.targetText)
    }

    func cancel() {
        loadingHint?.cancel()
        loadingHint = nil
        pending?.cancel()
        pending = nil
        if let dismissMonitor {
            NSEvent.removeMonitor(dismissMonitor)
            self.dismissMonitor = nil
        }
        if panel.isVisible { panel.dismiss() }
    }
}
