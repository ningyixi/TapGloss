import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var options: Preferences
    let shortcuts: ShortcutManager
    @Environment(\.colorScheme) private var scheme

    private var ink: Color {
        scheme == .dark ? Color(red: 0.38, green: 0.86, blue: 0.81) :
                          Color(red: 0.0, green: 0.37, blue: 0.39)
    }

    private var surface: Color {
        scheme == .dark ? Color(white: 0.19) : .white
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().frame(width: 58, height: 58).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("点译").font(.system(size: 23, weight: .bold))
                    Text("英语（美国） → 简体中文").foregroundStyle(.secondary).font(.system(size: 13))
                }
                Spacer()
                if options.trusted {
                    Toggle("双击取词", isOn: Binding(get: { options.enabled }, set: options.setEnabled))
                        .toggleStyle(.switch).tint(.teal)
                }
            }

            if !options.trusted {
                VStack(alignment: .leading, spacing: 8) {
                    Label("开启跨应用取词", systemImage: "accessibility")
                        .font(.system(size: 15, weight: .semibold))
                    Text("在「辅助功能」中打开 TapGloss 旁的开关。以后双击英文单词，中文释义就会出现在单词旁。")
                        .lineSpacing(3).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
                    Button("打开辅助功能设置…", action: options.openAccessibility)
                        .controlSize(.large).buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.0, green: 0.40, blue: 0.42))
                        .keyboardShortcut(.defaultAction).padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16).background(surface, in: RoundedRectangle(cornerRadius: 15))
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "cursorarrow.click.2").accessibilityHidden(true)
                    Text("双击下面的英文单词试一试")
                }
                .foregroundStyle(ink).font(.system(size: 13, weight: .medium))
                SampleLine { word, point in options.sample?(word, point) }.frame(height: 29)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
            .background(ink.opacity(scheme == .dark ? 0.11 : 0.065), in: RoundedRectangle(cornerRadius: 15))

            VStack(alignment: .leading, spacing: 12) {
                ShortcutSettings(manager: shortcuts)
                Divider()
                Toggle(isOn: Binding(get: { options.login }, set: options.setLogin)) {
                    Label("登录时自动启动", systemImage: "power").frame(maxWidth: .infinity, alignment: .leading)
                }
                if let message = options.loginMessage { Text(message).foregroundStyle(.secondary) }
                Divider()
                Toggle(isOn: Binding(get: { options.visualEnabled }, set: options.setVisual)) {
                    Label("屏幕识词", systemImage: "text.viewfinder").frame(maxWidth: .infinity, alignment: .leading)
                }
                Text("仅在读不到选区时，识别鼠标附近的小块画面。需要屏幕录制权限。")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if options.visualEnabled && !options.screenAllowed {
                    Button("打开屏幕录制设置…") { options.openPrivacy("ScreenCapture") }
                }
            }
            .toggleStyle(.switch).tint(.teal)
            .padding(16).background(surface, in: RoundedRectangle(cornerRadius: 15))

            Label("本机翻译，不保存查词记录，不自动读取剪贴板。", systemImage: "lock")
                .font(.system(size: 12)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .frame(width: 406, alignment: .leading)
        .padding(.horizontal, 24).padding(.top, 10).padding(.bottom, 20)
        .fixedSize()
        .background(scheme == .dark ? Color(white: 0.14) : Color(white: 0.955))
    }
}

/// A real text selection works before macOS approves access to other apps.
private struct SampleLine: NSViewRepresentable {
    var selected: (String, CGPoint) -> Void
    func makeNSView(context: Context) -> SampleText {
        let text = SampleText()
        text.drawsBackground = false
        text.isEditable = false
        text.isSelectable = true
        text.isRichText = false
        text.textContainer?.lineFragmentPadding = 0
        text.textContainer?.widthTracksTextView = true
        text.isHorizontallyResizable = false
        text.isVerticallyResizable = false
        text.string = "Every discovery begins with curiosity."
        text.font = NSFont(name: "Georgia", size: 20) ?? .systemFont(ofSize: 19)
        text.textColor = .labelColor
        text.selected = selected
        return text
    }

    func updateNSView(_ nsView: SampleText, context: Context) { nsView.selected = selected }
}

private final class SampleText: NSTextView {
    var selected: ((String, CGPoint) -> Void)?

    override func mouseDown(with event: NSEvent) {
        guard event.clickCount == 2, let window, let layoutManager, let textContainer else {
            super.mouseDown(with: event)
            return
        }
        var click = convert(event.locationInWindow, from: nil)
        click.x -= textContainerOrigin.x
        click.y -= textContainerOrigin.y
        guard layoutManager.usedRect(for: textContainer).contains(click) else { return }
        let index = layoutManager.characterIndex(for: click, in: textContainer,
                                                 fractionOfDistanceBetweenInsertionPoints: nil)
        guard index < (string as NSString).length else { return }
        let range = selectionRange(forProposedRange: NSRange(location: index, length: 0),
                                   granularity: .selectByWord)
        guard range.length > 0 else { return }
        window.makeFirstResponder(self)
        setSelectedRange(range)
        let text = (string as NSString).substring(with: range)
        selected?(text, window.convertPoint(toScreen: event.locationInWindow))
    }
}
