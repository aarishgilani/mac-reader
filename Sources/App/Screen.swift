import AppKit
import ScreenCaptureKit
import Vision

enum ReaderError: LocalizedError {
    case noWindow(String), noText, captureFailed, sleepTimer, voice(String)

    var errorDescription: String? {
        switch self {
        case .noWindow(let message), .voice(let message): return message
        case .noText: return "No readable text found on this page."
        case .captureFailed: return "Could not capture the window."
        case .sleepTimer: return "The sleep timer ended. Your book is open where the reading stopped."
        }
    }
}

/// What to read from.
enum Source { case books, frontWindow }

/// A window we are reading, and the app that owns it.
struct Target {
    let window: SCWindow
    let pid: pid_t
    var title: String? { window.title }
}

/// Finds windows, takes pictures of them and recognises the text.
enum Screen {
    static let booksID = "com.apple.iBooksX"

    static func findTarget(_ source: Source, windowID: CGWindowID? = nil) async throws -> Target {
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
        let me = ProcessInfo.processInfo.processIdentifier
        let candidates = content.windows.filter { window in
            guard let app = window.owningApplication, app.processID != me, window.windowLayer == 0,
                  window.frame.width > 250, window.frame.height > 250 else { return false }
            return source == .frontWindow || app.bundleIdentifier == booksID
        }
        // Stay with the same window for the whole session, otherwise take the front one.
        let order = frontToBack()
        let best = candidates.first { $0.windowID == windowID }
            ?? candidates.min { (order[$0.windowID] ?? .max) < (order[$1.windowID] ?? .max) }
        guard let window = best, let app = window.owningApplication else {
            throw ReaderError.noWindow(source == .books
                ? "Open a book in Apple Books first. Its window must be visible on this desktop."
                : "No window found to read.")
        }
        return Target(window: window, pid: app.processID)
    }

    private static func frontToBack() -> [CGWindowID: Int] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        var order: [CGWindowID: Int] = [:]
        for (index, info) in ((list as? [[String: Any]]) ?? []).enumerated() {
            if let number = info[kCGWindowNumber as String] as? NSNumber { order[number.uint32Value] = index }
        }
        return order
    }

    /// Captures only this window, even when others cover it.
    static func capture(_ target: Target) async throws -> CGImage {
        let filter = SCContentFilter(desktopIndependentWindow: target.window)
        let config = SCStreamConfiguration()
        config.width = Int(target.window.frame.width * 2)
        config.height = Int(target.window.frame.height * 2)
        config.scalesToFit = true   // otherwise a standard screen fills only a quarter of the picture
        config.showsCursor = false
        config.ignoreShadowsSingleWindow = true
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }

    static func recognise(_ image: CGImage) async throws -> [TextLine] {
        try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
            return (request.results ?? []).compactMap { observation -> TextLine? in
                guard let text = observation.topCandidates(1).first, text.confidence > 0.25 else { return nil }
                let box = observation.boundingBox   // origin is bottom left
                return TextLine(text: text.string, x: Double(box.minX), y: Double(1 - box.maxY),
                                w: Double(box.width), h: Double(box.height))
            }
        }.value
    }

    static func thumbnail(_ image: CGImage) throws -> Thumbnail {
        let side = Thumbnail.side
        var pixels = [UInt8](repeating: 0, count: side * side)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                          bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { throw ReaderError.captureFailed }
        return Thumbnail(pixels: pixels)
    }
}

/// Presses keys in Apple Books.
enum PageTurner {
    private static let rightArrow: CGKeyCode = 124

    /// The key goes to the Books process only, never to whatever app you are using.
    static func pressNext(_ target: Target) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: rightArrow, keyDown: down)
            event?.flags = [.maskNumericPad, .maskSecondaryFn]   // as a real arrow key
            event?.postToPid(target.pid)
        }
    }

    /// Chooses "Next Page" in the Books menu bar, if there is one. Works in the background.
    static func chooseNextPageMenu(_ target: Target) -> Bool {
        func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
            var result: CFTypeRef?
            AXUIElementCopyAttributeValue(element, name as CFString, &result)
            return result
        }
        func children(_ element: AXUIElement) -> [AXUIElement] {
            (value(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
        }
        let app = AXUIElementCreateApplication(target.pid)
        // Application → menu bar → menu titles → menus → items
        let bars = children(app).filter { (value($0, kAXRoleAttribute) as? String) == "AXMenuBar" }
        for item in bars.flatMap(children).flatMap(children).flatMap(children)
        where (value(item, kAXTitleAttribute) as? String) == "Next Page" {
            guard (value(item, kAXEnabledAttribute) as? Bool) == true else { return false }
            return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
        }
        return false
    }

    /// Brings the book window to the front.
    static func focus(_ target: Target) {
        let app = AXUIElementCreateApplication(target.pid)
        AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        var value: CFTypeRef?
        guard let title = target.title,
              AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return }
        for window in windows {
            var name: CFTypeRef?
            AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &name)
            if (name as? String) == title {
                AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                break
            }
        }
    }
}

/// The two macOS permissions this app needs.
enum Permissions {
    static var canSee: Bool { CGPreflightScreenCaptureAccess() }

    /// Adds Readingale to the Screen Recording list. macOS shows its own message the first time only.
    static func askToSee() { CGRequestScreenCaptureAccess() }

    /// Whether macOS has its own permission message on screen.
    static var isAsking: Bool {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains { $0[kCGWindowOwnerName as String] as? String == "universalAccessAuthWarn" }
    }

    /// Opens Privacy & Security, at one of its lists when given.
    static func openSettings(_ list: String?) {
        let page = "x-apple.systempreferences:com.apple.preference.security" + (list.map { "?" + $0 } ?? "")
        NSWorkspace.shared.open(URL(string: page)!)
    }

    /// From macOS 27.3, control is given for chosen apps in a list of its own.
    static var limitsControlToApps: Bool {
        if #available(macOS 27.3, *) { return true } else { return false }
    }

    /// Whether we may control Books. From macOS 27.3 access can be limited to chosen apps,
    /// which only shows up when asking about that app by name. Older versions ignore the extra key.
    static func canControlBooks(ask: Bool = false) -> Bool {
        if AXIsProcessTrusted() { return true }
        let options: [String: Any] = ["AXTrustedCheckOptionPrompt": ask,
                                      "AXTrustedCheckOptionTargetBundleIdentifier": Screen.booksID]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static var controlHelp: String {
        let pane = limitsControlToApps
            ? "System & App Protection Override. Click +, add Readingale, pick Choose Apps and add Books"
            : "Accessibility and turn on Readingale"
        return "Readingale can't turn pages yet. Open System Settings → Privacy & Security → \(pane). Then press Read again."
    }
}
