// Standalone smoke test using only images drawn in memory.
// swiftc -parse-as-library Sources/TapGloss/VisualReader.swift Tests/VisualChecks.swift -o .build/VisualChecks
import AppKit

@main
struct VisualChecks {
    static func main() {
        let screen = CGRect(x: -1920, y: -180, width: 1920, height: 1080)
        let point = CGPoint(x: -1100.5, y: 420.25)
        let region = VisualReader.region(at: point, screen: screen)!
        precondition(region.size == CGSize(width: 380, height: 88))
        precondition(VisualReader.region(at: .zero, screen: screen) == nil)
        let corner = VisualReader.region(at: CGPoint(x: -1, y: -179), screen: screen)!
        precondition(corner.minY == screen.minY && corner.maxX == screen.maxX)
        for scale: CGFloat in [1, 2] {
            let image = fixture(size: region.size, scale: scale)
            func read(x: CGFloat, y: CGFloat) -> String? {
                let p = CGPoint(x: region.minX + x, y: region.minY + y)
                return VisualReader.recognize(image, at: p, in: region)
            }
            precondition(read(x: 190, y: 44) == "language", "Highlighted English word")
            precondition(read(x: 190, y: 16) == "morning", "Adjacent line")
            precondition(read(x: 190, y: 72) == "evening", "Lower line")
            precondition(read(x: 105, y: 44) == "another", "Adjacent word")
            precondition(read(x: 354, y: 44) == nil, "Whitespace")
        }
        print("Passed on-device OCR checks with synthetic 1× and 2× images")
    }

    private static func fixture(size: CGSize, scale: CGFloat) -> CGImage {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale),
                                     pixelsHigh: Int(size.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0,
                                     bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: scale, y: scale)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        let style: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 17, weight: .regular),
            .foregroundColor: NSColor.black
        ]
        let advance = ("a" as NSString).size(withAttributes: style).width
        let left = size.width / 2 - advance * 12
        for (index, text) in ["another morning today", "another language today", "another evening today"].enumerated() {
            let y = size.height / 2 + CGFloat(1 - index) * 28
            if index == 1 {
                NSColor(calibratedRed: 0.67, green: 0.8, blue: 1, alpha: 1).setFill()
                NSRect(x: left + advance * 8, y: y - 11, width: advance * 8, height: 22).fill()
            }
            (text as NSString).draw(at: CGPoint(x: left, y: y - 10), withAttributes: style)
        }
        return bitmap.cgImage!
    }
}
