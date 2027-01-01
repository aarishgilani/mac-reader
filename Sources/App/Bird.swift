import AppKit
import SwiftUI

/// What the bird is up to. Each pose means one thing, in the panel and in the menu bar.
enum Mood { case ready, reading, paused, asleep }

struct Plumage: Equatable {
    let body: Color, wing: Color
    static let yellow = Plumage(body: Color(hex: 0xFFD84D), wing: Color(hex: 0xE0A800))
}

extension Voice {
    /// Each neural voice has its own bird. Apple's voices share the yellow one.
    var plumage: Plumage {
        switch id {
        case "af_bella": return Plumage(body: Color(hex: 0xF9B9CF), wing: Color(hex: 0xD5799F))
        case "af_nicole": return Plumage(body: Color(hex: 0xD0C0F2), wing: Color(hex: 0x9179C8))
        case "am_michael": return Plumage(body: Color(hex: 0x8CBCEA), wing: Color(hex: 0x4580B8))
        case "am_fenrir": return Plumage(body: Color(hex: 0xA3ADB8), wing: Color(hex: 0x66717D))
        case "bf_emma": return Plumage(body: Color(hex: 0xFFAB91), wing: Color(hex: 0xD9694C))
        case "bm_george": return Plumage(body: Color(hex: 0xC99A6B), wing: Color(hex: 0x875A36))
        case "bm_fable": return Plumage(body: Color(hex: 0x8CCFAE), wing: Color(hex: 0x43916F))
        default: return .yellow
        }
    }
}

extension Color {
    init(hex: Int) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let cloth = Color(hex: 0xB3261E), night = Color(hex: 0x2B1230), ink = Color(hex: 0x231815)
}

/// The bird from the app icon, in the icon's own coordinates.
struct Bird: View {
    static let width = 104.0, height = width * 460 / 650
    /// Where the feet are, from the top left.
    static let feet = CGPoint(x: width * 0.446, y: width * 0.689)

    var plumage = Plumage.yellow
    /// 0 is shut, 1 is wide open.
    var beak = 0.0
    var asleep = false
    var width = Bird.width
    var beakColor = Color.white

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 650, y: size.width / 650)
            context.translateBy(x: -222, y: -212)
            if asleep {
                context.concatenate(Art.nodding)
                context.fill(Art.restingBeak, with: .color(beakColor))
            } else {
                context.stroke(Art.legs, with: .color(Color(hex: 0x7D140E)), style: .init(lineWidth: 20, lineCap: .round))
                let shut = 1 - beak
                context.fill(Art.upperBeak.applying(Art.hinge(34 * shut)), with: .color(beakColor))
                context.fill(Art.lowerBeak.applying(Art.hinge(-26 * shut)), with: .color(beakColor))
            }
            context.fill(Art.body, with: .color(plumage.body))
            context.fill(Art.wing, with: .color(plumage.wing))
            if asleep {
                context.stroke(Art.closedEye, with: .color(.ink), style: .init(lineWidth: 12, lineCap: .round))
            } else {
                context.fill(Art.eye(19), with: .color(.ink))
            }
        }
        .frame(width: width, height: width * 460 / 650)
        .accessibilityHidden(true)
    }

    /// One-colour menu bar versions. macOS tints them to suit the menu bar.
    @MainActor static let menuBarReady = glyph(width: 700) { context in
        fill(Path(svg: "M752 282L872 316L756 346Z"), in: context)
        awake(in: context)
    }
    @MainActor static let menuBarReading = glyph(width: 870) { context in
        fill(Path(svg: "M750 276L872 226L764 316ZM764 320L856 356L750 362Z"), in: context)
        stroke(Path(svg: "M918 232C947 273 947 315 918 356M984 186C1036 258 1036 330 984 402"), 34, in: context)
        awake(in: context)
    }
    @MainActor static let menuBarAsleep = glyph(width: 870) { context in
        fill(Path(svg: "M1000 226C950 204 885 240 885 308C885 400 1030 440 1074 360C1000 370 960 290 1000 226Z"), in: context)
        context.concatenate(Art.nodding)
        fill(Path(svg: "M756 284L862 384L748 352Z"), in: context)
        fill(Art.body, in: context)
        context.setBlendMode(.clear)
        stroke(Art.closedEye, 24, in: context)
    }

    /// Draw this last: it cuts out the eye, and would cut out anything after it too.
    private static func awake(in context: CGContext) {
        fill(Art.body, in: context)
        stroke(Art.legs, 36, in: context)
        context.setBlendMode(.clear)
        fill(Art.eye(27), in: context)
    }

    private static func fill(_ path: Path, in context: CGContext) {
        context.addPath(path.cgPath)
        context.fillPath()
    }

    private static func stroke(_ path: Path, _ width: CGFloat, in context: CGContext) {
        context.addPath(path.cgPath)
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.strokePath()
    }

    private static func glyph(width: CGFloat, draw: @escaping (CGContext) -> Void) -> NSImage {
        let scale = 18.0 / 500
        let image = NSImage(size: NSSize(width: width * scale, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -222, y: -176)
            // A layer of its own, so clearing the eye leaves a hole and nothing else.
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            draw(context)
            context.endTransparencyLayer()
            return true
        }
        image.isTemplate = true
        return image
    }
}

private enum Art {
    static let body = Path(svg: "M232 372L262 318L392 432C440 396 500 376 548 352C556 268 612 222 672 226C722 229 756 262 766 300C770 316 770 330 768 342C772 480 680 606 520 606C410 606 340 548 306 452Z")
    static let wing = Path(svg: "M372 462C440 420 530 430 590 482C540 556 430 560 372 462Z")
    static let legs = Path(svg: "M478 590L478 656M546 590L546 656")
    static let upperBeak = Path(svg: "M756 268L858 240L766 316Z")
    static let lowerBeak = Path(svg: "M766 312L842 340L758 350Z")
    static let restingBeak = Path(svg: "M756 284L846 372L752 346Z")
    static let closedEye = Path(svg: "M664 290C681 307 700 307 718 294")
    /// Sunk onto its feet with the head forward.
    static let nodding = CGAffineTransform(translationX: -6, y: 52).concatenating(turn(15, x: 514, y: 658))

    static func eye(_ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: 692 - radius, y: 292 - radius, width: radius * 2, height: radius * 2))
    }
    static func hinge(_ degrees: Double) -> CGAffineTransform { turn(degrees, x: 764, y: 314) }
    private static func turn(_ degrees: Double, x: CGFloat, y: CGFloat) -> CGAffineTransform {
        CGAffineTransform(translationX: x, y: y).rotated(by: degrees * .pi / 180).translatedBy(x: -x, y: -y)
    }
}

private extension Path {
    /// Reads the M, L, C and Z commands of SVG path data.
    init(svg data: String) {
        self.init()
        let scanner = Scanner(string: data)
        func point() -> CGPoint { CGPoint(x: scanner.scanDouble() ?? 0, y: scanner.scanDouble() ?? 0) }
        while let command = scanner.scanCharacter() {
            switch command {
            case "M": move(to: point())
            case "L": addLine(to: point())
            case "C":
                let first = point(), second = point()
                addCurve(to: point(), control1: first, control2: second)
            default: closeSubpath()
            }
        }
    }
}
