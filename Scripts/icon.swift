#!/usr/bin/env swift
// Run from the repository root with swift Scripts/icon.swift.
import AppKit

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

private func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    let components = [16, 8, 0].map { CGFloat(hex >> $0 & 255) / 255 }
    return CGColor(colorSpace: rgb, components: components + [alpha])!
}

private func draw(in c: CGContext, size: Int) {
    // The 1024-unit canvas includes the transparent margin for a legacy .icns.
    let scale = CGFloat(size) / 1024
    c.translateBy(x: 0, y: CGFloat(size))
    c.scaleBy(x: scale, y: -scale)
    func fill(_ shape: CGPath, _ colors: [Int], from start: CGPoint, to end: CGPoint,
              shadowOffset: CGFloat, blur: CGFloat, opacity: CGFloat) {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -shadowOffset * scale), blur: blur * scale,
                    color: color(0x00182D, opacity))
        c.beginTransparencyLayer(auxiliaryInfo: nil)
        c.saveGState()
        c.addPath(shape)
        c.clip()
        let gradient = CGGradient(colorsSpace: rgb, colors: colors.map { color($0) } as CFArray, locations: nil)!
        c.drawLinearGradient(gradient, start: start, end: end, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        c.restoreGState()
        c.endTransparencyLayer()
        c.restoreGState()
    }

    // Smooth corners, drawn a quadrant at a time.
    let tile = CGMutablePath()
    tile.move(to: CGPoint(x: 100, y: 512))
    for turn in 0..<4 {
        let transform = CGAffineTransform(translationX: 512, y: 512).rotated(by: CGFloat(turn) * .pi / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x - 512, y: y - 512).applying(transform) }
        tile.addLine(to: p(100, 375))
        tile.addCurve(to: p(139, 180), control1: p(100, 272), control2: p(105, 226))
        tile.addCurve(to: p(180, 139), control1: p(150, 164), control2: p(164, 150))
        tile.addCurve(to: p(375, 100), control1: p(226, 105), control2: p(272, 100))
    }
    tile.closeSubpath()
    fill(tile, [0x22C5AE, 0x008689, 0x024365], from: CGPoint(x: 330, y: 100), to: CGPoint(x: 720, y: 924),
         shadowOffset: 15, blur: 24, opacity: 0.28)

    // Both halves of the book share one curved leaf, mirrored at the spine.
    let page = CGMutablePath()
    page.move(to: CGPoint(x: 503, y: 354))
    page.addCurve(to: CGPoint(x: 275, y: 285), control1: CGPoint(x: 451, y: 311), control2: CGPoint(x: 379, y: 273))
    page.addQuadCurve(to: CGPoint(x: 246, y: 317), control: CGPoint(x: 246, y: 287))
    page.addLine(to: CGPoint(x: 246, y: 617))
    page.addQuadCurve(to: CGPoint(x: 280, y: 648), control: CGPoint(x: 246, y: 650))
    page.addCurve(to: CGPoint(x: 503, y: 713), control1: CGPoint(x: 364, y: 643), control2: CGPoint(x: 431, y: 663))
    page.closeSubpath()
    let book = CGMutablePath()
    for sign: CGFloat in [1, -1] {
        let side = CGAffineTransform(translationX: 512, y: 0).scaledBy(x: sign, y: 1).translatedBy(x: -512, y: 0)
        book.addPath(page, transform: side)
        book.addPath(page, transform: side.translatedBy(x: -43, y: 47).scaledBy(x: 1.085, y: 1))
    }
    fill(book, [0xD2FFF6, 0x6AD7CA, 0x45A9AB], from: CGPoint(x: 512, y: 326), to: CGPoint(x: 512, y: 746),
         shadowOffset: 27, blur: 48, opacity: 0.4)
    for sign: CGFloat in [1, -1] {
        c.saveGState()
        c.translateBy(x: 512, y: 0)
        c.scaleBy(x: sign, y: 1)
        c.translateBy(x: -512, y: 0)
        let tones = sign > 0 ? [0xFFFFFF, 0xFCFFFC, 0xD4F2F2] : [0xFFFFFF, 0xF3FFFF, 0xB5E4EA]
        fill(page, tones, from: CGPoint(x: 330, y: 498), to: CGPoint(x: 503, y: 498),
             shadowOffset: 8, blur: 14, opacity: 0.16)
        c.restoreGState()
    }

    if size >= 32 {
        c.setLineCap(.round)
        c.setStrokeColor(color(0x8ACECB))
        c.setLineWidth(29)
        for line: CGFloat in [0, 71] {
            c.move(to: CGPoint(x: 313, y: 398 + line))
            c.addQuadCurve(to: CGPoint(x: 434, y: 428 + line), control: CGPoint(x: 381, y: 399 + line))
            c.strokePath()
        }
    }

    // The highlighted word extends into a small speech bubble.
    let highlight = CGMutablePath()
    highlight.move(to: CGPoint(x: 597, y: 383))
    highlight.addLine(to: CGPoint(x: 802, y: 383))
    highlight.addQuadCurve(to: CGPoint(x: 839, y: 420), control: CGPoint(x: 839, y: 383))
    highlight.addLine(to: CGPoint(x: 839, y: 503))
    highlight.addQuadCurve(to: CGPoint(x: 802, y: 540), control: CGPoint(x: 839, y: 540))
    highlight.addLine(to: CGPoint(x: 695, y: 540))
    highlight.addLine(to: CGPoint(x: 625, y: 596))
    highlight.addQuadCurve(to: CGPoint(x: 607, y: 587), control: CGPoint(x: 607, y: 609))
    highlight.addLine(to: CGPoint(x: 607, y: 540))
    highlight.addLine(to: CGPoint(x: 597, y: 540))
    highlight.addQuadCurve(to: CGPoint(x: 560, y: 503), control: CGPoint(x: 560, y: 540))
    highlight.addLine(to: CGPoint(x: 560, y: 420))
    highlight.addQuadCurve(to: CGPoint(x: 597, y: 383), control: CGPoint(x: 560, y: 383))
    highlight.closeSubpath()
    fill(highlight, [0xFFE575, 0xFFB01D], from: CGPoint(x: 669, y: 385), to: CGPoint(x: 701, y: 586),
         shadowOffset: 12, blur: 24, opacity: 0.17)

    if size < 32 { return }
    // Two dots for the two clicks that reveal a translation.
    c.setFillColor(color(0x005763))
    for center: CGFloat in [658, 742] {
        c.fillEllipse(in: CGRect(x: center - 24, y: 438, width: 48, height: 48))
    }
}

private func png(size: Int) throws -> Data {
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                            space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(in: context, size: size)
    let image = NSBitmapImageRep(cgImage: context.makeImage()!)
    return image.representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: ".build/icon/AppIcon.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for dimension in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = "icon_\(dimension)x\(dimension)\(factor == 1 ? "" : "@2x").png"
        try png(size: dimension * factor).write(to: folder.appendingPathComponent(name))
    }
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", folder.path, "-o", "Assets/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
