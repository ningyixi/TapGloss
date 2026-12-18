import AppKit
import SwiftUI
import Translation

@MainActor
final class ParagraphModel: ObservableObject {
    @Published var source = "" { didSet { if source != oldValue { schedule() } } }
    @Published private(set) var result = ""
    @Published private(set) var hint = "译文会显示在这里"
    @Published private(set) var busy = false
    @Published private(set) var failed = false
    private var task: Task<Void, Never>?

    func schedule() {
        task?.cancel()
        result = ""
        failed = false
        busy = false
        let input = source.trimmingCharacters(in: .whitespacesAndNewlines)
        hint = "译文会显示在这里"
        guard !input.isEmpty else { return }
        hint = "停止输入后自动翻译"
        task = Task {
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            guard #available(macOS 26, *) else {
                hint = "段落翻译需要 macOS 26 或更高版本。"
                return
            }
            busy = true
            hint = "正在翻译…"
            let session = TranslationSession(installedSource: .init(identifier: "en-US"),
                                             target: .init(identifier: "zh-Hans"))
            let ready = await session.isReady
            guard !Task.isCancelled else { return }
            defer { if !Task.isCancelled { busy = false } }
            guard ready else {
                hint = "请在系统设置的「语言与地区」中下载英语和简体中文翻译语言包。"
                failed = true
                return
            }
            do {
                let response = try await session.translate(input)
                guard !Task.isCancelled else { return }
                hint = ""
                result = response.targetText
            } catch {
                guard !Task.isCancelled else { return }
                hint = "翻译未完成，请重试或将长文分段输入。"
                failed = true
            }
        }
    }
}

private struct ParagraphView: View {
    @ObservedObject var model: ParagraphModel
    @State private var copied = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("英语（美国）").fontWeight(.medium)
                Spacer()
                Button("清空") { model.source = "" }.disabled(model.source.isEmpty)
            }
            ZStack(alignment: .topLeading) {
                TextEditor(text: $model.source)
                    .scrollContentBackground(.hidden).font(.system(size: 16))
                    .padding(10)
                if model.source.isEmpty {
                    Text("输入或粘贴英文段落…").foregroundStyle(.secondary)
                        .font(.system(size: 16)).padding(.horizontal, 15).padding(.top, 10)
                        .allowsHitTesting(false)
                }
            }
            .frame(minHeight: 95, maxHeight: .infinity)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            HStack {
                Text("简体中文").fontWeight(.medium)
                if model.busy { ProgressView().controlSize(.small) }
                Spacer()
                if model.failed {
                    Button("重试") { model.schedule() }
                } else {
                    Button(copied ? "已复制" : "复制译文") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(model.result, forType: .string)
                        copied = true
                    }.disabled(model.result.isEmpty)
                }
            }
            ScrollView {
                Text(model.result.isEmpty ? model.hint : model.result)
                    .font(.system(size: 16)).lineSpacing(4)
                    .foregroundStyle(model.result.isEmpty ? Color.secondary : Color.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            }
            .frame(minHeight: 95, maxHeight: .infinity)
            .background(Color.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
        }
        .padding(16)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: model.result) { copied = false }
    }
}

@MainActor
final class ParagraphWindow: NSWindow, NSWindowDelegate {
    let model = ParagraphModel()

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 490, height: 365),
                   styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        title = "点译 · 段落翻译"
        isReleasedWhenClosed = false
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        level = .floating
        contentMinSize = NSSize(width: 330, height: 310)
        let host = NSHostingView(rootView: ParagraphView(model: model))
        host.sizingOptions = []
        contentView = host
        center()
        setFrameAutosaveName("TapGlossParagraph")
        delegate = self
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        contentView?.layoutSubtreeIfNeeded()
        if let editor = Self.editor(in: contentView) {
            editor.isAutomaticQuoteSubstitutionEnabled = false
            editor.isAutomaticSpellingCorrectionEnabled = false
            makeFirstResponder(editor)
            editor.selectAll(nil)
        }
    }

    private static func editor(in view: NSView?) -> NSTextView? {
        if let text = view as? NSTextView, text.isEditable { return text }
        for child in view?.subviews ?? [] {
            if let found = editor(in: child) { return found }
        }
        return nil
    }

    func windowWillClose(_ notification: Notification) { model.source = "" }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.keyCode == 53, (firstResponder as? NSTextView)?.hasMarkedText() != true {
            close()
            return true
        }
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
            switch event.charactersIgnoringModifiers {
            case "w": close(); return true
            case "v": return NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: self)
            case "c": return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: self)
            case "x": return NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: self)
            case "a": return NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: self)
            case "z": undoManager?.undo(); return true
            default: break
            }
        }
        return super.performKeyEquivalent(with: event)
    }
}
