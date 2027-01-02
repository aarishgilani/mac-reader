// Draws the panel's top, the menu bar birds and the real panel to PNG files: panel-test <folder>
import AppKit
import SwiftUI

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

@MainActor func draw(_ name: String, _ view: some View) {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .light))
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: .aqua)
    window.contentView = host
    window.orderFrontRegardless()
    RunLoop.main.run(until: Date() + 0.8)
    let image = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: image)
    try! image.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
    window.close()
}
@MainActor func stage(_ mood: Mood, _ title: String, _ text: String, _ place: Place = Place(), _ voice: Int = 0, beak: Double = 0) -> some View {
    Stage(mood: mood, title: title, text: text, place: place, pagesTurned: 0, plumage: Voice.neural[voice].plumage) { _ in beak }
        .frame(width: 330)
}

MainActor.assumeIsolated {
    let usage = Usage()
    let long = "However little known the feelings or views of such a man may be on his first entering a neighbourhood, this truth is so well fixed in the minds of the surrounding families, that he is considered the rightful property of some one or other of their daughters."
    draw("stages", HStack(alignment: .top, spacing: 12) {
        VStack(spacing: 12) {
            stage(.ready, "Ready", "Open a book, then press Read.")
            stage(.reading, "Reading Pride and Prejudice by Jane Austen", long, Place(index: 1, count: 4), 5, beak: 1)
        }
        VStack(spacing: 12) {
            stage(.paused, "Paused", "Mr. Bennet replied that he had not.", Place(index: 3, count: 4), 3)
            stage(.asleep, "Asleep", "The sleep timer ended. Your book is open where the reading stopped.")
        }
        VStack(spacing: 12) {
            stage(.ready, "Ready", "Readingale can't turn pages yet. Open System Settings → Privacy & Security → System & App Protection Override. Click +, add Readingale, pick Choose Apps and add Books. Then press Read again.")
            HStack(spacing: 20) {
                ForEach([Bird.menuBarReady, Bird.menuBarReading, Bird.menuBarAsleep], id: \.self) { Image(nsImage: $0) }
            }
            HStack(spacing: 20) {
                ForEach([Bird.menuBarReady, Bird.menuBarReading, Bird.menuBarAsleep], id: \.self) {
                    Image(nsImage: $0).resizable().scaledToFit().frame(height: 60)
                }
            }
        }
    }.padding(12).background(Color(white: 0.85)))
    let steps: [Updates.Step] = [
        .checking, .upToDate, .available(version: "1.7.0", notes: "• Let the bird sing louder\n• Read faster in long chapters"),
        .downloading(0.4), .installing, .failed("An error occurred while downloading the update. Please try again later."),
    ]
    draw("panel", HStack(alignment: .top, spacing: 12) {
        ForEach(0..<3) { column in
            VStack(spacing: 12) {
                ForEach([column, column + 3], id: \.self) { index in
                    Panel(reader: Reader(), updates: Updates(showing: steps[index]), setup: Setup(reader: Reader(), usage: usage), usage: usage).background(Color(nsColor: .windowBackgroundColor))
                }
            }
        }
    }.padding(12).background(Color(white: 0.85)))
    let setup: [[Setup.Step]] = [[.see, .turn, .hear], [.reopen, .voice, .read], [.move]]
    draw("setup", HStack(alignment: .top, spacing: 12) {
        ForEach(setup, id: \.self) { column in
            VStack(spacing: 12) {
                ForEach(column, id: \.self) { step in
                    let reader = Reader()
                    SetupView(setup: Setup(reader: reader, usage: usage, showing: step), reader: reader, usage: usage)
                }
            }
        }
    }.padding(12).background(Color(white: 0.85)))
}
