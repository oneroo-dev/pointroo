import AppKit
import ApplicationServices

/// Reads the Accessibility element under a global point (top-left origin).
enum AXProbe {
    static var trusted: Bool { AXIsProcessTrusted() }

    static func askForTrust() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    private static let system = AXUIElementCreateSystemWide()

    /// The element under the point of the window in front that is not Pointroo's own (the drawing overlay sits on top while Option
    /// is held, so the system-wide lookup would find the overlay). Asks the owner of that window directly.
    static func elementIgnoringOwnWindows(at p: CGPoint) -> Element? {
        guard trusted else { return nil }
        let own = ProcessInfo.processInfo.processIdentifier
        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
        for info in list {
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != own,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let boundsDictionary = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDictionary), bounds.contains(p) else { continue }
            return element(at: p, in: AXUIElementCreateApplication(pid)).0
        }
        return nil
    }

    static func element(at p: CGPoint, in root: AXUIElement? = nil) -> (Element?, window: String?, url: String?) {
        guard trusted else { return (nil, nil, nil) }
        let lookup = root ?? system
        AXUIElementSetMessagingTimeout(lookup, 0.25)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(lookup, Float(p.x), Float(p.y), &hit) == .success, let el = hit else {
            return (nil, nil, nil)
        }
        var path: [String] = []
        var window: String?
        var url: String?
        var cur: AXUIElement? = parent(of: el)
        var depth = 0
        while let c = cur, depth < 12 {
            let role = string(c, kAXRoleAttribute) ?? "?"
            let name = string(c, kAXTitleAttribute) ?? string(c, kAXDescriptionAttribute) ?? string(c, kAXIdentifierAttribute)
            path.insert(name.map { "\(role) '\(clip($0, 60))'" } ?? role, at: 0)
            if role == kAXWindowRole, window == nil { window = string(c, kAXTitleAttribute) }
            if role == "AXWebArea", url == nil { url = urlString(c) }
            cur = parent(of: c)
            depth += 1
        }
        let web = Element.cleanWebAttributes(identifier: string(el, "AXDOMIdentifier"), classes: stringList(el, "AXDOMClassList"))
        let e = Element(
            role: string(el, kAXRoleAttribute),
            subrole: string(el, kAXSubroleAttribute),
            title: string(el, kAXTitleAttribute).map { clip($0, 200) },
            label: string(el, kAXDescriptionAttribute).map { clip($0, 200) },
            value: string(el, kAXValueAttribute).map { clip($0, 400) },
            help: string(el, kAXHelpAttribute).map { clip($0, 200) },
            identifier: string(el, kAXIdentifierAttribute),
            frame: frame(el).map(Rect.init),
            path: path,
            domIdentifier: web.identifier,
            domClasses: web.classes)
        return (e, window, url)
    }

    private static func parent(of e: AXUIElement) -> AXUIElement? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, kAXParentAttribute as CFString, &v) == .success, let v,
              CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    private static func string(_ e: AXUIElement, _ attr: String) -> String? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, attr as CFString, &v) == .success, let v else { return nil }
        if let s = v as? String { return s.isEmpty ? nil : s }
        if let n = v as? NSNumber { return n.stringValue }
        if let u = v as? URL { return u.absoluteString }
        return nil
    }

    private static func stringList(_ e: AXUIElement, _ attr: String) -> [String]? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, attr as CFString, &v) == .success, let v else { return nil }
        return v as? [String]
    }

    private static func urlString(_ e: AXUIElement) -> String? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, "AXURL" as CFString, &v) == .success, let v else { return nil }
        return (v as? URL)?.absoluteString ?? (v as? String)
    }

    private static func frame(_ e: AXUIElement) -> CGRect? {
        var pv: CFTypeRef?, sv: CFTypeRef?
        guard AXUIElementCopyAttributeValue(e, kAXPositionAttribute as CFString, &pv) == .success,
              AXUIElementCopyAttributeValue(e, kAXSizeAttribute as CFString, &sv) == .success,
              let pv, let sv else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        AXValueGetValue(pv as! AXValue, .cgPoint, &p)
        AXValueGetValue(sv as! AXValue, .cgSize, &s)
        return CGRect(origin: p, size: s)
    }

    private static func clip(_ s: String, _ n: Int) -> String {
        let one = s.replacingOccurrences(of: "\n", with: " ")
        return one.count > n ? String(one.prefix(n)) + "…" : one
    }
}
