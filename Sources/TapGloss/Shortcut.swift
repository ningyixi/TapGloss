import AppKit
import Carbon.HIToolbox
import SwiftUI

struct Shortcut: Codable, Equatable {
    let key: UInt32
    let flags: UInt32
    let label: String
    static let standard = Shortcut(key: UInt32(kVK_ANSI_T), flags: UInt32(optionKey | cmdKey), label: "⌥⌘T")

    static func from(_ event: NSEvent) -> Shortcut? {
        let mods = event.modifierFlags
        guard !mods.intersection([.command, .control, .option]).isEmpty else { return nil }
        var flags: UInt32 = 0
        var label = ""
        for (mask, value, symbol): (NSEvent.ModifierFlags, Int, String) in [
            (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
        ] where mods.contains(mask) {
            flags |= UInt32(value)
            label += symbol
        }
        guard let value = event.charactersIgnoringModifiers?.uppercased(), value.count == 1,
              let char = value.unicodeScalars.first, (32...126).contains(char.value) else { return nil }
        return Shortcut(key: UInt32(event.keyCode), flags: flags, label: label + (value == " " ? "空格" : value))
    }
}

@MainActor
final class ShortcutManager: ObservableObject {
    @Published private(set) var enabled = false
    @Published private(set) var shortcut: Shortcut
    @Published private(set) var recording = false
    @Published private(set) var message: String?
    var action: (() -> Void)?
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var monitor: Any?
    private let defaults: UserDefaults
    private static let signature: UInt32 = 0x54474C53

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        shortcut = defaults.data(forKey: "shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
    }

    func start() {
        guard handler == nil else { return }
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let context, let event,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x54474C53 else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated {
                let manager = Unmanaged<ShortcutManager>.fromOpaque(context).takeUnretainedValue()
                if manager.enabled && !manager.recording { manager.action?() }
            }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        if !defaults.bool(forKey: "paragraphDisabled") { setEnabled(true) }
    }

    func setEnabled(_ value: Bool) {
        finishRecording()
        message = nil
        if let hotKey { UnregisterEventHotKey(hotKey); self.hotKey = nil }
        enabled = value && register(shortcut)
        defaults.set(!value, forKey: "paragraphDisabled")
    }

    private func register(_ choice: Shortcut) -> Bool {
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        guard handler != nil, RegisterEventHotKey(choice.key, choice.flags, id, GetApplicationEventTarget(), 0, &hotKey) == noErr else {
            message = "快捷键不可用，请换一组。"
            return false
        }
        return true
    }

    func record() {
        if recording { finishRecording(); return }
        if let hotKey { UnregisterEventHotKey(hotKey); self.hotKey = nil }
        recording = true
        message = nil
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == kVK_Escape { self.finishRecording() }
            else if let candidate = Shortcut.from(event) { self.accept(candidate) }
            else { self.message = "请按住 ⌘、⌥ 或 ⌃，再按字母、数字或空格。" }
            return nil
        }
    }

    func accept(_ candidate: Shortcut) {
        guard recording, register(candidate) else { return }
        shortcut = candidate
        defaults.set(try? JSONEncoder().encode(candidate), forKey: "shortcut")
        defaults.set(false, forKey: "paragraphDisabled")
        enabled = true
        finishRecording()
    }

    func finishRecording() {
        guard recording else { return }
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        recording = false
        message = nil
        if enabled && hotKey == nil { enabled = register(shortcut) }
    }

    func stop() {
        finishRecording()
        if let hotKey { UnregisterEventHotKey(hotKey); self.hotKey = nil }
        if let handler { RemoveEventHandler(handler); self.handler = nil }
    }
}

struct ShortcutSettings: View {
    @ObservedObject var manager: ShortcutManager
    var body: some View {
        HStack {
            Label("段落翻译", systemImage: "text.alignleft")
            Spacer()
            Button(manager.recording ? "按下组合键…" : manager.shortcut.label) { manager.record() }
                .help("点击修改全局快捷键，按 Esc 取消")
                .disabled(!manager.enabled && manager.message == nil && !manager.recording)
            Toggle("段落翻译", isOn: Binding(get: { manager.enabled }, set: manager.setEnabled)).labelsHidden()
        }
        if let message = manager.message {
            Text(message).font(.callout).foregroundStyle(.secondary)
        }
    }
}
