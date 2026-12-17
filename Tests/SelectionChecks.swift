// Compile this file alongside SelectionReader.swift and run in a macOS GUI session.
// All AX requests target our own invisible window. No accessibility grant needed.
import AppKit
import Carbon.HIToolbox

@main
struct SelectionChecks {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.loginwindow" {
            print("SKIP: the locked desktop does not route Accessibility hit tests to the fixture.")
            return
        }
        guard !IsSecureEventInputEnabled() else {
            fail("Secure input is active. Close any password prompt before testing.")
        }
        guard let primary = NSScreen.screens.first else { fail("No desktop available.") }
        let window = NSWindow(contentRect: NSRect(x: 50, y: 200, width: 260, height: 80),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        let editor = NSTextView(frame: window.contentView!.bounds)
        window.contentView = editor
        editor.string = "sample                 another"
        editor.font = .systemFont(ofSize: 16)
        let range = NSRange(location: 0, length: 6)
        editor.setSelectedRange(range)
        window.makeFirstResponder(editor)
        window.orderFrontRegardless()

        Task { @MainActor in
            // Let AppKit finish launching and publish the focused element.
            try? await Task.sleep(for: .milliseconds(100))
            let box = editor.firstRect(forCharacterRange: range, actualRange: nil)
            guard !box.isEmpty else { fail("Could not locate selected text.") }
            let point = CGPoint(x: box.midX, y: primary.frame.maxY - box.midY)
            let result = await read(point)
            guard case .selected("sample") = result else {
                fail("Expected the selected word, got \(result).")
            }

            // Keep the click inside the editor but outside the selected range.
            let elsewhere = CGPoint(x: point.x + 120, y: point.y)
            guard case .ignore = await read(elsewhere) else {
                fail("Stale selection was accepted.")
            }

            let secure = NSSecureTextField(frame: editor.bounds)
            secure.stringValue = "sample"
            window.contentView = secure
            window.makeFirstResponder(secure)
            secure.selectText(nil)
            guard case .ignore = await read(point) else {
                fail("Secure field allowed a lookup or fallback.")
            }
            window.makeFirstResponder(nil)
            window.orderOut(nil)
            print("Selection checks passed (selected word, stale range, secure input).")
            exit(EXIT_SUCCESS)
        }
        app.run()
    }

    static func read(_ point: CGPoint) async -> SelectionReader.Result {
        await Task.detached { SelectionReader.read(pid: getpid(), point: point) }.value
    }

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(EXIT_FAILURE)
    }
}
