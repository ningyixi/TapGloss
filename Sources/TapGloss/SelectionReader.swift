import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Read a double-click selection on a worker queue. All coordinates here use
/// the Accessibility / Quartz convention (origin at the primary screen's top left).
enum SelectionReader {
    enum Result: Sendable {
        case selected(String)
        case unavailable   // Recognized text context, optional fallback allowed.
        case retry         // Tree unavailable or incomplete. AX retry only.
        case ignore
    }

    static func read(pid: pid_t, point: CGPoint) -> Result {
        guard pid > 0, !IsSecureEventInputEnabled() else { return .ignore }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.06)

        // Asking for the app role wakes Chromium's accessibility tree without
        // switching editors into screen-reader mode. Its first reply can lag.
        guard let appInfo = attributes(app, [kAXRoleAttribute, kAXFocusedUIElementAttribute]) else {
            return .retry
        }
        var hit: AXUIElement?
        AXUIElementCopyElementAtPosition(app, Float(point.x), Float(point.y), &hit)
        let focus = element(appInfo[kAXFocusedUIElementAttribute])
        let clicked = hit.flatMap(Node.init)
        let sameTarget = hit == focus
        let focused = sameTarget ? clicked : focus.flatMap(Node.init)

        // Inspect both ends before asking for any text, even when the view
        // under the pointer is just a child of the actual text editor.
        if clicked?.blocked == true || focused?.secure == true { return .ignore }
        if let a = clicked?.window, let b = focused?.window, a != b { return .ignore }
        if (hit != nil && clicked == nil) || (focus != nil && focused == nil) { return .retry }
        if clicked == nil && focused == nil { return .retry }

        // TextEdit typically exposes the selection on the focused text area.
        // PDF and web views can expose it on a leaf or an enclosing document.
        let deadline = ContinuousClock.now + .milliseconds(85)
        var current = clicked
        var textContext = false
        for depth in 0..<9 {
            guard ContinuousClock.now < deadline else { return .retry }
            if let node = current {
                if node.blocked { return .ignore }
                if node.contains(point) {
                    textContext = textContext || node.isText
                    if let result = node.selection(at: point) { return result }
                }
            }
            if depth == 0, !sameTarget, let focused, !focused.blocked, focused.contains(point) {
                textContext = textContext || focused.isText
                if let result = focused.selection(at: point) { return result }
            }
            guard let parent = current?.parent else { break }
            if parent == focus { break }
            guard let ancestor = Node(parent) else { return .retry }
            if ancestor.role == kAXWindowRole || ancestor.role == kAXApplicationRole { break }
            current = ancestor
        }
        if IsSecureEventInputEnabled() { return .ignore }
        if textContext { return .unavailable }
        return (clicked ?? focused)?.isContainer == true ? .retry : .ignore
    }

    private struct Node {
        let ref: AXUIElement
        let role: String
        let secure: Bool
        let window: AXUIElement?
        let parent: AXUIElement?
        let frame: CGRect?

        init?(_ ref: AXUIElement) {
            AXUIElementSetMessagingTimeout(ref, 0.04)
            guard let info = attributes(ref, [
                kAXRoleAttribute, kAXSubroleAttribute, kAXWindowAttribute,
                kAXParentAttribute, kAXPositionAttribute, kAXSizeAttribute
            ]), let role = info[kAXRoleAttribute] as? String else { return nil }
            self.ref = ref
            self.role = role
            secure = role == kAXSecureTextFieldSubrole ||
                info[kAXSubroleAttribute] as? String == kAXSecureTextFieldSubrole
            window = element(info[kAXWindowAttribute])
            parent = element(info[kAXParentAttribute])
            var origin = CGPoint.zero
            var size = CGSize.zero
            if unpack(info[kAXPositionAttribute], .cgPoint, &origin),
               unpack(info[kAXSizeAttribute], .cgSize, &size), size.width > 0, size.height > 0 {
                frame = CGRect(origin: origin, size: size)
            } else {
                frame = nil
            }
        }

        var blocked: Bool {
            switch role {
            case kAXButtonRole, kAXRadioButtonRole, kAXCheckBoxRole, kAXPopUpButtonRole,
                 kAXMenuButtonRole, kAXMenuItemRole, kAXMenuBarItemRole, kAXMenuBarRole,
                 kAXMenuRole, kAXDockItemRole, kAXSliderRole, kAXScrollBarRole,
                 kAXSplitterRole, kAXToolbarRole, kAXDisclosureTriangleRole:
                return true
            default:
                return secure
            }
        }

        var isText: Bool {
            switch role {
            case kAXTextFieldRole, kAXStaticTextRole, kAXHeadingRole, kAXComboBoxRole,
                 kAXLayoutAreaRole, "AXTextArea", "AXWebArea", "AXDocument", "AXPDFPage":
                return true
            default:
                return false
            }
        }

        // Before Chromium has loaded its document, the target can be an
        // otherwise empty scroll area. Reading its role starts that work.
        var isContainer: Bool {
            switch role {
            case kAXGroupRole, kAXWindowRole, kAXApplicationRole, kAXScrollAreaRole:
                return true
            default:
                return false
            }
        }

        func contains(_ point: CGPoint) -> Bool {
            frame?.insetBy(dx: -4, dy: -4).contains(point) ?? true
        }

        func selection(at point: CGPoint) -> Result? {
            // Never read AXValue or a document's entire contents.
            guard let info = attributes(ref, [
                kAXSelectedTextAttribute, kAXSelectedTextRangeAttribute,
                kAXSelectedTextMarkerRangeAttribute
            ]) else { return nil }

            let raw = info[kAXSelectedTextRangeAttribute]
            var range = CFRange()
            let hasRange = unpack(raw, .cfRange, &range) && range.location >= 0 && range.length > 0
            let marker = info[kAXSelectedTextMarkerRangeAttribute]
            let hasMarker = marker.map { CFGetTypeID($0) == AXTextMarkerRangeGetTypeID() } ?? false
            var text = info[kAXSelectedTextAttribute] as? String
            if text?.isEmpty != false, let raw, hasRange, range.length <= 128 {
                text = parameter(kAXStringForRangeParameterizedAttribute, raw) as? String
            }
            if text?.isEmpty != false, let marker, hasMarker {
                text = parameter(kAXStringForTextMarkerRangeParameterizedAttribute, marker) as? String
            }
            guard let text, !text.isEmpty else { return nil }
            guard text.utf16.count <= 128 else { return .ignore }

            // A previously focused editor may still report its old selection.
            var box = CGRect.zero
            if let raw, hasRange {
                _ = unpack(parameter(kAXBoundsForRangeParameterizedAttribute, raw), .cgRect, &box)
            }
            if box.isEmpty, let marker, hasMarker {
                _ = unpack(parameter(kAXBoundsForTextMarkerRangeParameterizedAttribute, marker), .cgRect, &box)
            }
            if !box.isEmpty && !box.insetBy(dx: -6, dy: -6).contains(point) { return .ignore }
            return IsSecureEventInputEnabled() ? .ignore : .selected(text)
        }

        private func parameter(_ name: String, _ argument: CFTypeRef) -> CFTypeRef? {
            var output: CFTypeRef?
            guard AXUIElementCopyParameterizedAttributeValue(ref, name as CFString, argument, &output) == .success
            else { return nil }
            return output
        }
    }

    /// Batch queries to minimize synchronous round trips. Missing attributes
    /// can be NSNull or AXError values, so validate all returned CF types.
    private static func attributes(_ ref: AXUIElement, _ keys: [String]) -> [String: CFTypeRef]? {
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(ref, keys as CFArray, [], &values) == .success,
              let values, CFArrayGetCount(values) == keys.count else { return nil }
        return Dictionary(uniqueKeysWithValues: zip(keys, values as [AnyObject]))
    }

    private static func element(_ value: CFTypeRef?) -> AXUIElement? {
        guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func unpack<T>(_ value: CFTypeRef?, _ kind: AXValueType, _ destination: inout T) -> Bool {
        guard let value, CFGetTypeID(value) == AXValueGetTypeID() else { return false }
        let ax = value as! AXValue
        guard AXValueGetType(ax) == kind else { return false }
        return withUnsafeMutablePointer(to: &destination) { AXValueGetValue(ax, kind, $0) }
    }
}
