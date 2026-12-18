import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let options = Preferences()
    private lazy var lookups = LookupController(options: options, url: Bundle.main.url(forResource: "gloss", withExtension: "sqlite3"))
    private var item: NSStatusItem!
    let shortcuts = ShortcutManager()
    private lazy var paragraph = ParagraphWindow()
    private var settings: NSWindow?
    private var checkAccess: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        options.onChange = { [weak self] in self?.update() }
        options.sample = { [weak self] word, point in self?.lookups.trySample(word, at: point) }
        shortcuts.action = { [weak self] in self?.showParagraph() }
        shortcuts.start()
        update()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(switchedApp),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        if !options.trusted { showSettings() }
    }

    private func trackAccess() {
        if options.trusted {
            checkAccess?.invalidate()
            checkAccess = nil
        } else if checkAccess == nil {
            checkAccess = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.options.refresh() }
            }
            checkAccess?.tolerance = 0.25
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return true
    }

    func applicationDidBecomeActive(_ notification: Notification) { options.refresh() }

    @objc private func switchedApp() { lookups.cancel() }

    private func update() {
        trackAccess()
        lookups.updateMonitoring()
        let symbol = !options.trusted ? "book.closed" : (options.enabled ? "book.fill" : "pause.circle")
        let state = !options.trusted ? "需要辅助功能权限" : (options.enabled ? "双击英文单词查看中文" : "双击取词已暂停")
        item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "点译")
        item.button?.image?.isTemplate = true
        item.button?.toolTip = "点译 · " + state
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        options.refresh()
        menu.removeAllItems()
        func add(_ title: String, _ selector: Selector, key: String = "") -> NSMenuItem {
            let entry = menu.addItem(withTitle: title, action: selector, keyEquivalent: key)
            entry.target = self
            return entry
        }
        menu.addItem(.sectionHeader(title: "点译  ·  英语（美国）→ 简体中文"))
        if shortcuts.enabled {
            _ = add("段落翻译    " + shortcuts.shortcut.label, #selector(showParagraph))
        }
        if options.trusted {
            add("双击取词", #selector(toggle)).state = options.enabled ? .on : .off
            if let app = NSWorkspace.shared.frontmostApplication,
               let id = app.bundleIdentifier, options.canExclude(id), let name = app.localizedName {
                let entry = add("在「\(name)」中停用", #selector(exclude(_:)))
                entry.state = options.allows(id) ? .off : .on
                entry.representedObject = id
            }
        } else {
            _ = add("开启辅助功能…", #selector(requestAccess))
        }
        _ = add("设置与试用…", #selector(showSettings), key: ",")
        menu.addItem(.separator())
        _ = add("退出点译", #selector(quit), key: "q")
    }

    @objc private func requestAccess() { options.openAccessibility() }
    @objc private func toggle() { options.setEnabled(!options.enabled) }
    @objc private func exclude(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { options.toggleExclusion(id) }
    }

    @objc private func showSettings() {
        options.refresh()
        if settings == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 454, height: 500),
                                  styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "TapGloss"
            window.isReleasedWhenClosed = false
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            let host = NSHostingView(rootView: SettingsView(options: options, shortcuts: shortcuts))
            host.sizingOptions = [.preferredContentSize, .minSize, .maxSize]
            window.contentView = host
            window.setContentSize(host.fittingSize)
            window.center()
            window.delegate = self
            settings = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }

    @objc private func showParagraph() {
        lookups.cancel()
        paragraph.present()
    }

    func windowDidResignKey(_ notification: Notification) { shortcuts.finishRecording() }
    func applicationWillTerminate(_ notification: Notification) { shortcuts.stop() }
    func windowWillClose(_ notification: Notification) { shortcuts.finishRecording(); lookups.cancel() }
    @objc private func quit() { NSApp.terminate(nil) }
}
