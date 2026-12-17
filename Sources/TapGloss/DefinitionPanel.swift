import AppKit
import AVFAudio
import GlossCore

/// A passive dictionary card. Even a pronunciation click leaves the reader's
/// app and selection active.
@MainActor
final class DefinitionPanel: NSPanel {
    private let titleLabel = NSTextField(labelWithString: "")
    private let lemmaLabel = NSTextField(labelWithString: "")
    private let definition = NSTextField(wrappingLabelWithString: "")
    private let speak = SpeechButton()
    private lazy var speech = AVSpeechSynthesizer()
    private var expiry: Timer?
    var onExpiry: (() -> Void)?
    private let padding: CGFloat = 16

    override var canBecomeMain: Bool { false }
    override var canBecomeKey: Bool { false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        hasShadow = true
        backgroundColor = .clear
        isOpaque = false
        hidesOnDeactivate = false
        isFloatingPanel = true
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
        animationBehavior = .none

        let card = NSVisualEffectView()
        card.blendingMode = .behindWindow
        card.material = .popover
        card.state = .active
        card.wantsLayer = true
        card.layer?.cornerRadius = 15
        card.layer?.cornerCurve = .continuous
        card.layer?.masksToBounds = true
        card.layer?.borderColor = NSColor.white.withAlphaComponent(0.23).cgColor
        card.layer?.borderWidth = 0.5
        contentView = card

        let titleFont = NSFont.systemFont(ofSize: 18, weight: .semibold)
        titleLabel.font = NSFont(descriptor: titleFont.fontDescriptor.withDesign(.serif)
                                 ?? titleFont.fontDescriptor, size: 18)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        lemmaLabel.font = .systemFont(ofSize: 12)
        lemmaLabel.textColor = .secondaryLabelColor
        lemmaLabel.lineBreakMode = .byTruncatingMiddle
        speak.title = ""
        speak.image = NSImage(systemSymbolName: "speaker.wave.2", accessibilityDescription: "美式英语发音")
        speak.isBordered = false
        speak.bezelStyle = .accessoryBarAction
        speak.contentTintColor = .secondaryLabelColor
        speak.toolTip = "朗读美式英语"
        speak.target = self
        speak.action = #selector(pronounce)
        definition.font = .systemFont(ofSize: 16, weight: .medium)
        definition.maximumNumberOfLines = 6
        definition.lineBreakMode = .byWordWrapping
        for item in [titleLabel, lemmaLabel, speak, definition] as [NSView] { card.addSubview(item) }
    }

    func show(_ word: String, gloss: Gloss?, at point: CGPoint, loading: Bool = false) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main else { return }
        titleLabel.stringValue = word
        let lemma = gloss?.headword ?? word
        lemmaLabel.stringValue = lemma.lowercased() == word.lowercased() ? "" : "原形  " + lemma
        definition.stringValue = gloss?.meaning ?? (loading ? "正在本机翻译…" : "未找到中文释义")
        definition.textColor = gloss == nil ? .secondaryLabelColor : .labelColor
        let titleWidth = ceil(titleLabel.intrinsicContentSize.width) + 6
        let lemmaWidth = lemmaLabel.stringValue.isEmpty ? 0 : ceil(lemmaLabel.intrinsicContentSize.width + 17)
        let textWidth = (definition.stringValue as NSString).size(withAttributes: [.font: definition.font!]).width
        let inner = min(298, max(138, ceil(textWidth) + 6, titleWidth + lemmaWidth + 34))
        let labelHeight = ceil(definition.cell!.cellSize(forBounds:
            NSRect(x: 0, y: 0, width: inner, height: 1000)).height)
        let size = CGSize(width: inner + padding * 2, height: 13 + labelHeight + 7 + 24 + 11)
        let bounds = PopupLayout.frame(at: point, size: size, visible: screen.visibleFrame)
        setFrame(bounds, display: false)
        let top = bounds.height - 35
        let shownTitle = min(inner - 32, titleWidth)
        titleLabel.frame = NSRect(x: padding - 2, y: top + 1, width: shownTitle, height: 23)
        let remaining = inner - 32 - shownTitle - 10
        lemmaLabel.isHidden = remaining < 48
        lemmaLabel.frame = NSRect(x: padding + shownTitle + 8, y: top + 2, width: max(0, remaining), height: 17)
        speak.frame = NSRect(x: bounds.width - padding - 21, y: top - 1, width: 28, height: 26)
        definition.frame = NSRect(x: padding - 2, y: 13, width: inner, height: labelHeight)
        invalidateShadow()
        orderFrontRegardless()
        scheduleExpiry(after: 6)
    }

    func dismiss() {
        expiry?.invalidate()
        expiry = nil
        orderOut(nil)
    }

    private func scheduleExpiry(after seconds: TimeInterval) {
        expiry?.invalidate()
        expiry = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.frame.contains(NSEvent.mouseLocation) {
                    self.scheduleExpiry(after: 1)
                } else {
                    self.dismiss()
                    self.onExpiry?()
                }
            }
        }
    }

    @objc private func pronounce() {
        let utterance = AVSpeechUtterance(string: titleLabel.stringValue)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        speech.stopSpeaking(at: .immediate)
        speech.speak(utterance)
    }
}

private final class SpeechButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
