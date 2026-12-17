import CoreGraphics
import Foundation

public enum EnglishWord {
    // Preserve case for Apple/apple, US/us and programming terms.
    public static func clean(_ selected: String) -> String? {
        guard selected.utf16.prefix(129).count <= 128 else { return nil }
        let word = selected
            .trimmingCharacters(in: .whitespacesAndNewlines.union(edges))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‑", with: "-")
            .replacingOccurrences(of: "‐", with: "-")
        guard (1...64).contains(word.utf8.count) else { return nil }
        var separator = true
        for c in word.utf8 {
            switch c {
            case 65...90, 97...122: separator = false
            case 39, 45: // apostrophe, hyphen
                if separator { return nil }
                separator = true
            case 46: // allow initialisms like U.S., never treat a URL as a word
                if separator || !word.split(separator: ".").allSatisfy({ $0.count == 1 }) { return nil }
                separator = true
            default: return nil
            }
        }
        return separator ? nil : word
    }

    private static let edges = CharacterSet(charactersIn: "“”‘’「」『』《》【】（）()[]{}<>'\".,!?;:，。！？、；：…—–")
}

public enum PopupLayout {
    /// AppKit points, positive Y upwards. Stay off the line being read.
    public static func frame(at point: CGPoint, size: CGSize, visible: CGRect) -> CGRect {
        let safe = visible.insetBy(dx: 8, dy: 8)
        let width = min(size.width, safe.width)
        let height = min(size.height, safe.height)
        let x = max(safe.minX, min(point.x - 34, safe.maxX - width))
        let below = point.y - 21 - height
        let y = below >= safe.minY ? below : min(point.y + 21, safe.maxY - height)
        return CGRect(x: x.rounded(), y: max(safe.minY, y).rounded(), width: width, height: height)
    }

    /// Quartz and AppKit both use the primary display as their reference.
    public static func flipped(_ point: CGPoint, mainHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: mainHeight - point.y)
    }

    public static func flipped(_ rect: CGRect, mainHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: mainHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
