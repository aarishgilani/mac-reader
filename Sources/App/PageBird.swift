import AppKit
import SwiftUI

/// The bird on the book itself. It stands on the first letter of the sentence being read.
///
/// macOS has no way to attach a window to another app's window, and its "window moved" notice can come late during a
/// drag. So while the bird is out, it looks up where the book window is on every frame and goes along.
@MainActor
final class PageBird {
    struct Look { var mood: Mood, plumage: Plumage, loudness: Double }

    var isOn = false { didSet { update() } }
    /// What the bird is up to, asked for while it is out.
    var look: () -> Look = { Look(mood: .ready, plumage: .yellow, loudness: 0) }
    /// True once the window no longer has the size the sentence was found at.
    private(set) var isOutOfDate = false

    private var perch: (spot: Spot, window: CGWindowID, size: CGSize)?
    private var timer: Timer?
    private var frame = 0, lastMoved = 0
    private var origin = CGPoint.zero
    /// Feet, from the top left of the book window.
    private var feet: CGPoint?
    private var hop: (from: CGPoint, start: TimeInterval)?

    private let model = PageBirdModel()
    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .normal
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: PageBirdView(model: model))
        return panel
    }()

    /// Hops to a sentence. `size` is the window's size when the sentence was found.
    func stand(on spot: Spot, window: CGWindowID, size: CGSize) {
        perch = (spot, window, size)
        update()
    }

    func leave() {
        perch = nil
        update()
    }

    private func update() {
        if isOn && perch != nil {
            if timer == nil {
                let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.tick() }
                }
                RunLoop.main.add(timer, forMode: .common)
                self.timer = timer
            }
            tick()
        } else {
            timer?.invalidate()
            timer = nil
            hide()
        }
    }

    private func hide() {
        feet = nil
        hop = nil
        if panel.isVisible { panel.orderOut(nil) }
    }

    private func tick() {
        guard let perch else { return }
        frame += 1
        let look = look()
        // Nothing to animate while it waits, so look less often until the window moves.
        if look.mood != .reading && hop == nil && panel.isVisible && frame - lastMoved > 60 && frame % 6 != 0 { return }

        guard let window = Self.window(perch.window) else { return hide() }
        isOutOfDate = abs(window.width - perch.size.width) > 1 || abs(window.height - perch.size.height) > 1
        if isOutOfDate { return hide() }
        if window.origin != origin {
            origin = window.origin
            lastMoved = frame
        }

        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let line = perch.spot.h * window.height
        // About as tall as the gap above the sentence and the line before it, which has been read already.
        let width = min(max(line * 1.5, 16), 60) * 650 / 460
        let target = CGPoint(x: perch.spot.x * window.width, y: perch.spot.y * window.height + line * 0.12)
        if let feet, feet != target, !still {
            hop = (feet, ProcessInfo.processInfo.systemUptime)
            model.set(\.facesLeft, target.x < feet.x - width)
        }
        feet = target

        var point = target
        if let hop {
            let part = min((ProcessInfo.processInfo.systemUptime - hop.start) / 0.42, 1)
            let eased = part * part * (3 - 2 * part)
            point.x = hop.from.x + (target.x - hop.from.x) * eased
            point.y = hop.from.y + (target.y - hop.from.y) * eased - sin(part * .pi) * width * 0.4
            if part == 1 {
                self.hop = nil
                model.set(\.facesLeft, false)
            }
        }

        model.set(\.plumage, look.plumage)
        model.set(\.asleep, look.mood == .asleep)
        model.set(\.width, width)
        if frame % 5 == 0 || look.mood != .reading {
            model.set(\.beak, look.mood != .reading ? 0 : still ? 0.6 : look.loudness)
        }

        // The window list counts down from the top of the main screen, AppKit up from its bottom.
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let height = width * 460 / 650
        let place = NSRect(x: window.minX + point.x - width * 0.446,
                           y: top - (window.minY + point.y - width * 0.689) - height, width: width, height: height)
        if panel.frame.size != place.size { panel.setFrame(place, display: true) } else { panel.setFrameOrigin(place.origin) }
        if !panel.isVisible || frame % 6 == 0 { keepOnBook(perch.window) }
    }

    /// Stays directly above the book, and so below anything that covers the book.
    private func keepOnBook(_ book: CGWindowID) {
        let above = CGWindowListCopyWindowInfo([.optionOnScreenAboveWindow], book) as? [[String: Any]]
        let nearest = above?.last?[kCGWindowNumber as String] as? Int
        if nearest != panel.windowNumber || !panel.isVisible { panel.order(.above, relativeTo: Int(book)) }
    }

    /// Where a window is, or nil when it isn't on screen.
    private static func window(_ id: CGWindowID) -> CGRect? {
        guard let info = (CGWindowListCopyWindowInfo([.optionIncludingWindow], id) as? [[String: Any]])?.first,
              info[kCGWindowIsOnscreen as String] as? Bool == true,
              let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }
}

@MainActor
private final class PageBirdModel: ObservableObject {
    @Published var plumage = Plumage.yellow
    @Published var beak = 0.0
    @Published var asleep = false
    @Published var facesLeft = false
    @Published var width = Bird.width

    /// Sets only real changes, so the bird is not redrawn on every frame.
    func set<Value: Equatable>(_ key: ReferenceWritableKeyPath<PageBirdModel, Value>, _ value: Value) {
        if self[keyPath: key] != value { self[keyPath: key] = value }
    }
}

private struct PageBirdView: View {
    @ObservedObject var model: PageBirdModel

    var body: some View {
        // A white beak would vanish on white paper.
        Bird(plumage: model.plumage, beak: model.beak, asleep: model.asleep, width: model.width, beakColor: .cloth)
            .scaleEffect(x: model.facesLeft ? -1 : 1, anchor: UnitPoint(x: 0.446, y: 0.5))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
