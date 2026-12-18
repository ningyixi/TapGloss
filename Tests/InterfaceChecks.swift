import AppKit
import Carbon.HIToolbox
import GlossCore
import SwiftUI

@main
struct InterfaceChecks {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        Task { @MainActor in
            try await Task.sleep(for: .milliseconds(500))
            _ = delegate.applicationShouldHandleReopen(app, hasVisibleWindows: true)
            try await Task.sleep(for: .milliseconds(200))
            guard let settings = app.windows.first(where: { $0.title == "TapGloss" }),
                  let body = settings.contentView, let text = findText(body) else { fail("No practice sentence") }
            print("Settings \(body.bounds), sample \(text.frame), view width \(text.textContainer?.size.width ?? -1)")
            guard body.bounds.contains(body.convert(text.bounds, from: text)),
                  text.bounds.width > 325 else { fail("Practice sentence clipped") }
            settings.appearance = NSAppearance(named: .aqua)
            try await Task.sleep(for: .milliseconds(120))
            try snapshot(body, "settings")
            let selected = (text.string as NSString).range(of: "curiosity")
            let bounds = text.firstRect(forCharacterRange: selected, actualRange: nil)
            let cursor = settings.convertPoint(fromScreen: CGPoint(x: bounds.midX, y: bounds.midY))
            let now = ProcessInfo.processInfo.systemUptime
            @MainActor func makeEvent(_ type: NSEvent.EventType) -> NSEvent {
                NSEvent.mouseEvent(with: type, location: cursor, modifierFlags: [], timestamp: now,
                                   windowNumber: settings.windowNumber, context: nil,
                                   eventNumber: 2, clickCount: 2, pressure: 1)!
            }
            // Deliver only to our own sample NSTextView; never post a system input event.
            app.postEvent(makeEvent(.leftMouseUp), atStart: true)
            text.mouseDown(with: makeEvent(.leftMouseDown))
            try await Task.sleep(for: .milliseconds(100))
            guard let popup = app.windows.compactMap({ $0 as? DefinitionPanel }).first, popup.isVisible,
                  let card = popup.contentView else { fail("Popup missing for \(text.selectedRange())") }
            guard !popup.isKeyWindow, text.selectedRange() == selected else { fail("Lost original selection") }
            let labels = card.subviews.compactMap { ($0 as? NSTextField)?.stringValue }
            guard labels.contains("curiosity"), labels.contains(where: { $0.contains("好奇心") }) else {
                fail("Expected the offline meaning in the popup, got \(labels)")
            }
            popup.appearance = NSAppearance(named: .aqua)
            try await Task.sleep(for: .milliseconds(120))
            try snapshot(card, "definition")
            popup.appearance = NSAppearance(named: .darkAqua)
            settings.appearance = popup.appearance
            if NSWorkspace.shared.frontmostApplication?.bundleIdentifier != "com.apple.loginwindow" {
                let localPoint = CGPoint(x: bounds.midX, y: NSScreen.screens[0].frame.height - bounds.midY)
                let start = ContinuousClock.now
                let response = await Task.detached { SelectionReader.read(pid: getpid(), point: localPoint) }.value
                guard case .selected("curiosity") = response else {
                    fail("Selected sample not accessible through AX: \(response)")
                }
                let dictionary = try OfflineDictionary(url: Bundle.main.url(forResource: "gloss", withExtension: "sqlite3")!)
                let word = EnglishWord.clean("curiosity")!
                popup.show(word, gloss: dictionary.lookup(word), at: CGPoint(x: bounds.midX, y: bounds.midY))
                print("Same-process AX read, dictionary open and popup update: \(start.duration(to: .now)).")
            } else {
                print("SKIP: AX timing requires an unlocked desktop.")
            }
            popup.show("begins", gloss: Gloss(headword: "begin", meaning: "开始"), at: settings.frame.origin)
            try await Task.sleep(for: .milliseconds(160))
            try snapshot(card, "lemma-dark")
            try snapshot(body, "settings-dark")
            popup.show("implementation", gloss: Gloss(headword: "implementation",
                       meaning: "实现；实施，执行；落实计划，完成任务；测试折行显示的效果。"),
                       at: settings.frame.origin)
            try await Task.sleep(for: .milliseconds(100))
            try snapshot(card, "lines")
            popup.dismiss()
            guard !popup.isVisible else { fail("Popup failed to close") }
            let controller = LookupController(options: Preferences(), url: Bundle.main.url(forResource: "gloss", withExtension: "sqlite3"))
            controller.trySample("missedwordxyz", at: settings.frame.origin)
            await Task.yield()
            controller.trySample("hello", at: settings.frame.origin)
            try await Task.sleep(for: .milliseconds(290))
            let current = controller.panel.contentView!.subviews.compactMap { ($0 as? NSTextField)?.stringValue }
            guard current.contains("hello"), current.contains(where: { $0.contains("你好") }) else {
                fail("The most recent lookup must win")
            }
            controller.cancel()
            guard !controller.panel.isVisible else { fail("Cancellation left a popup") }
            print("Practice double-click, local translation, focus, selection and cancellation checks passed.")
            if let translated = await LookupController.systemTranslation("language") {
                print("System fallback available. language → \(translated.meaning)")
            } else {
                print("System fallback unavailable on this machine.")
            }
            let shortcuts = delegate.shortcuts
            shortcuts.setEnabled(false)
            precondition(!shortcuts.enabled)
            shortcuts.record()
            shortcuts.accept(Shortcut(key: 17, flags: 6912, label: "⌃⌥⇧⌘T"))
            precondition(shortcuts.enabled && !shortcuts.recording)
            precondition(ShortcutManager().shortcut == shortcuts.shortcut)
            shortcuts.record()
            shortcuts.finishRecording()
            precondition(shortcuts.enabled && !shortcuts.recording)
            var event: EventRef?
            var id = EventHotKeyID(signature: 0x54474C53, id: 1)
            precondition(CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed),
                                     GetCurrentEventTime(), 0, &event) == noErr)
            precondition(SetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), MemoryLayout<EventHotKeyID>.size, &id) == noErr)
            precondition(SendEventToEventTarget(event, GetApplicationEventTarget()) == noErr)
            ReleaseEvent(event)
            try await Task.sleep(for: .milliseconds(150))
            guard let panel = app.windows.compactMap({ $0 as? ParagraphWindow }).first,
                  let editor = findEditor(panel.contentView!) else { fail("Missing paragraph editor") }
            print("Editor focused:", panel.firstResponder === editor)
            editor.insertText("Discard this", replacementRange: NSRange(location: 0, length: 0))
            try await Task.sleep(for: .milliseconds(100))
            guard panel.model.source == "Discard this" else { fail("Editing did not update translation input") }
            panel.model.source = "Every discovery begins with curiosity. We learn something new every day."
            try await Task.sleep(for: .milliseconds(250))
            precondition(!panel.model.busy && panel.model.result.isEmpty)
            for _ in 0..<80 {
                try await Task.sleep(for: .milliseconds(100))
                if !panel.model.result.isEmpty || panel.model.failed { break }
            }
            print("Paragraph result:", panel.model.result, panel.model.hint)
            if #available(macOS 26, *), !panel.model.failed {
                precondition(panel.model.result.contains("好奇"))
            }
            try await Task.sleep(for: .milliseconds(100))
            try snapshot(panel.contentView!, "paragraph")
            panel.close()
            precondition(panel.model.source.isEmpty && panel.model.result.isEmpty)
            shortcuts.stop()
            UserDefaults.standard.removeObject(forKey: "shortcut")
            UserDefaults.standard.removeObject(forKey: "paragraphDisabled")
            print("Paragraph and shortcut checks passed.")
            exit(EXIT_SUCCESS)
        }
        withExtendedLifetime(delegate) { app.run() }
    }

    @MainActor
    static func findEditor(_ root: NSView) -> NSTextView? {
        if let text = root as? NSTextView, text.isEditable { return text }
        return root.subviews.compactMap(findEditor).first
    }

    @MainActor
    static func findText(_ root: NSView) -> NSTextView? {
        if let text = root as? NSTextView, text.string.contains("curiosity") { return text }
        return root.subviews.compactMap(findText).first
    }

    @MainActor
    static func snapshot(_ view: NSView, _ name: String) throws {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { fail("No image") }
        view.cacheDisplay(in: view.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ".build/\(name).png"))
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(EXIT_FAILURE)
    }
}
