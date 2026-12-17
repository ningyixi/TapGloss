import Carbon.HIToolbox
import ScreenCaptureKit
import Vision

/// Optional fallback for a text view that doesn't expose its selection.
/// All geometry except Vision's normalized boxes is in Quartz screen points.
enum VisualReader {
    static func word(at point: CGPoint, screen: CGRect) async -> String? {
        guard #available(macOS 15.2, *), !Task.isCancelled, !IsSecureEventInputEnabled(),
              let region = region(at: point, screen: screen), CGPreflightScreenCaptureAccess(),
              let image = try? await SCScreenshotManager.captureImage(in: region),
              !Task.isCancelled, !IsSecureEventInputEnabled() else { return nil }

        let token = recognize(image, at: point, in: region)
        return Task.isCancelled || IsSecureEventInputEnabled() ? nil : token
    }

    static func region(at point: CGPoint, screen: CGRect) -> CGRect? {
        guard screen.contains(point) else { return nil }
        let width = min(380, screen.width)
        let height = min(88, screen.height)
        return CGRect(x: min(max(floor(point.x - width / 2), screen.minX), screen.maxX - width),
                      y: min(max(floor(point.y - height / 2), screen.minY), screen.maxY - height),
                      width: width, height: height)
    }

    private static let token = try! NSRegularExpression(pattern: #"\b[A-Za-z]+(?:['’‑-][A-Za-z]+)*\b"#)

    static func recognize(_ image: CGImage, at point: CGPoint, in region: CGRect) -> String? {
        guard region.contains(point) else { return nil }
        let request = VNRecognizeTextRequest()
        request.recognitionLanguages = ["en-US"]
        request.recognitionLevel = .accurate
        request.minimumTextHeight = 0.05
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image)
        do { try handler.perform([request]) } catch { return nil }

        // Map the click to Vision's bottom-left coordinate system, independent
        // of the display's pixel density and the display's global origin.
        let click = CGPoint(x: (point.x - region.minX) / region.width,
                            y: (region.maxY - point.y) / region.height)
        for observation in request.results ?? [] {
            guard let line = observation.topCandidates(1).first, line.confidence >= 0.45 else { continue }
            let text = line.string
            for match in token.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let range = Range(match.range, in: text),
                      let rect = try? line.boundingBox(for: range)?.boundingBox else { continue }
                // Permit a small amount of leading above and below the glyphs.
                // Never choose a neighboring word just because it is closest.
                if rect.insetBy(dx: 0, dy: -2 / region.height).contains(click) {
                    return String(text[range])
                }
            }
        }
        return nil
    }
}
