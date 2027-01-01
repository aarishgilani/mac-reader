import SwiftUI

/// How far the reading is through the page on screen.
struct Place: Equatable {
    var index = 0, count = 1
    /// 0 at the first sentence, 1 at the last.
    var part: Double { count > 1 ? Double(index) / Double(count - 1) : 0 }
}

/// The top of the panel: the bird stands on the page, and steps right with every sentence.
struct Stage: View {
    let mood: Mood
    let title: String
    let text: String
    let place: Place
    let pagesTurned: Int
    let plumage: Plumage
    /// How loud the voice is at a moment, 0 to 1.
    let loudness: (Date) -> Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var facesLeft = false

    private var isActive: Bool { mood == .reading || mood == .paused }
    private var feetX: Double { 62 + (isActive ? place.part : 0) * 200 }

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .frame(height: 108, alignment: .top)
                .overlay(alignment: .bottomLeading) { bird }
                .zIndex(1)
            page
        }
        .background(mood == .asleep ? Color.night : .cloth)
        .animation(reduceMotion ? nil : .easeInOut(duration: 1), value: mood == .asleep)
        .onChange(of: pagesTurned) {
            guard !reduceMotion else { return }
            facesLeft = true
            Task {
                try? await Task.sleep(for: .milliseconds(800))
                facesLeft = false
            }
        }
    }

    private var bird: some View {
        TimelineView(.animation(minimumInterval: 0.08, paused: mood != .reading)) { time in
            Bird(plumage: plumage,
                 beak: mood != .reading ? 0 : reduceMotion ? 0.6 : loudness(time.date),
                 asleep: mood == .asleep)
        }
        .scaleEffect(x: facesLeft ? -1 : 1, anchor: UnitPoint(x: 0.446, y: 0.5))
        .keyframeAnimator(initialValue: 0.0, trigger: feetX) { view, lift in
            view.offset(y: lift)
        } keyframes: { _ in
            CubicKeyframe(reduceMotion ? 0 : -14, duration: 0.18)
            CubicKeyframe(0, duration: 0.2)
        }
        // Lower its feet onto the edge of the page.
        .offset(x: feetX - Bird.feet.x, y: Bird.height - Bird.feet.y + 2)
        .animation(reduceMotion ? nil : .easeInOut(duration: facesLeft ? 0.8 : 0.38), value: feetX)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 9) {
            if isActive {
                GeometryReader { space in
                    Capsule().fill(Color.cloth.opacity(0.15))
                    Capsule().fill(Color.cloth)
                        .frame(width: space.size.width * Double(place.index + 1) / Double(place.count))
                }
                .frame(height: 3)
                .accessibilityElement()
                .accessibilityLabel("Sentence \(place.index + 1) of \(place.count) on this page")
            }
            Text(text)
                .font(.system(size: 14.5, design: .serif))
                .lineSpacing(3)
                .foregroundStyle(Color.ink)
                .lineLimit(isActive ? 4 : nil)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        // A steady height while reading, so the controls below stay put.
        .frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
        .background(mood == .asleep ? Color(hex: 0xD9CBD6) : .white)
        .overlay { if !reduceMotion { leaf } }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3))
        .padding(.horizontal, 12)
    }

    /// A blank page that swings over when the book turns.
    private var leaf: some View {
        LinearGradient(colors: [Color(hex: 0xE9DFDB), .white, .white, Color(hex: 0xD3BFB8)], startPoint: .leading, endPoint: .trailing)
            .keyframeAnimator(initialValue: 90.0, trigger: pagesTurned) { view, angle in
                view.rotation3DEffect(.degrees(-angle), axis: (0, 1, 0), anchor: .leading, perspective: 0.4)
                    .opacity(angle >= 90 ? 0 : 1)
            } keyframes: { _ in
                MoveKeyframe(0)
                CubicKeyframe(90, duration: 0.76)
            }
            .allowsHitTesting(false)
    }
}
