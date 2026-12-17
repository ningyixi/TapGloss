import CoreGraphics
import Foundation
import GlossCore

for (input, output) in [("  “separate.” ", "separate"), ("don't", "don't"),
                        ("pet’s", "pet's"), ("a", "a"), ("US", "US"),
                        ("weight‑bearing", "weight-bearing"), ("【Happy】", "Happy"),
                        ("U.S.", "U.S"), ("learn\n", "learn")] {
    precondition(EnglishWord.clean(input) == output, input)
}
for input in [" ", "。", "123", "123abc", "2FA", "中文", "co--op", "read-",
              "a'b c", "https://example.com", "example.com", "A@B.com", "type_",
              "text\nmore", String(repeating: "x", count: 65)] {
    precondition(EnglishWord.clean(input) == nil, input)
}
let mainHeight: CGFloat = 900
for screen in [CGRect(x: 0, y: 20, width: 1440, height: 850),
               CGRect(x: -1920, y: -300, width: 1920, height: 1080),
               CGRect(x: 50, y: 900, width: 1280, height: 780)] {
    let quartz = PopupLayout.flipped(screen, mainHeight: mainHeight)
    precondition(PopupLayout.flipped(quartz, mainHeight: mainHeight) == screen)
    for x in [screen.minX, screen.midX, screen.maxX] {
        for y in [screen.minY, screen.midY, screen.maxY] {
            let point = CGPoint(x: x, y: y)
            let frame = PopupLayout.frame(at: point, size: CGSize(width: 310, height: 119), visible: screen)
            precondition(screen.contains(frame) && (frame.minY >= y + 20 || frame.maxY <= y - 20))
        }
    }
}
print("Token filtering and multi-display positioning passed.")
try runDictionaryTests()
