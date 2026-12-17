import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class Preferences: ObservableObject {
    @Published private(set) var trusted = AXIsProcessTrusted()
    @Published private(set) var enabled = !UserDefaults.standard.bool(forKey: "paused")
    @Published private(set) var login = SMAppService.mainApp.status == .enabled
    @Published private(set) var visualEnabled = UserDefaults.standard.bool(forKey: "ocr")
    @Published private(set) var screenAllowed = false
    @Published private(set) var loginMessage: String?
    private var excluded = Set(UserDefaults.standard.stringArray(forKey: "excluded") ?? [])
    var onChange: (() -> Void)?
    var sample: ((String, CGPoint) -> Void)?
    private static let protected = Set([
        "com.apple.Passwords", "com.apple.keychainaccess", "com.apple.loginwindow",
        "com.agilebits.onepassword7", "com.1password.1password", "com.bitwarden.desktop",
        "com.apple.SecurityAgent", "com.apple.dock"
    ])

    func refresh() {
        let authorized = AXIsProcessTrusted()
        if trusted != authorized {
            trusted = authorized
            onChange?()
        }
        let allowed = visualEnabled && CGPreflightScreenCaptureAccess()
        if screenAllowed != allowed { screenAllowed = allowed }
        let active = SMAppService.mainApp.status == .enabled
        if login != active { login = active }
    }

    func allows(_ id: String?) -> Bool {
        guard let id else { return true }
        return !Self.protected.contains(id) && !excluded.contains(id) && id != Bundle.main.bundleIdentifier
    }

    func canExclude(_ id: String) -> Bool {
        id != Bundle.main.bundleIdentifier && !Self.protected.contains(id)
    }

    func toggleExclusion(_ id: String) {
        if !excluded.insert(id).inserted { excluded.remove(id) }
        UserDefaults.standard.set(excluded.sorted(), forKey: "excluded")
        onChange?()
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        UserDefaults.standard.set(!value, forKey: "paused")
        onChange?()
    }

    func setLogin(_ value: Bool) {
        loginMessage = nil
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            loginMessage = "请在「系统设置 → 通用 → 登录项与扩展」中设置。"
        }
        refresh()
        if SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    func setVisual(_ value: Bool) {
        visualEnabled = value
        UserDefaults.standard.set(value, forKey: "ocr")
        if value && !CGPreflightScreenCaptureAccess() { _ = CGRequestScreenCaptureAccess() }
        refresh()
        onChange?()
    }

    func openAccessibility() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        openPrivacy("Accessibility")
    }

    func openPrivacy(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + pane) {
            NSWorkspace.shared.open(url)
        }
    }
}
