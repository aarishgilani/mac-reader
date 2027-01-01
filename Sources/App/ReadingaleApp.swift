import SwiftUI

@main
struct ReadingaleApp: App {
    @StateObject private var reader = Reader()
    @StateObject private var updates = Updates()

    init() {
        // Without this, writing to a voice helper that has died would end the app.
        signal(SIGPIPE, SIG_IGN)
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(reader: reader, updates: updates)
        } label: {
            switch reader.mood {
            case .reading: Image(nsImage: Bird.menuBarReading).accessibilityLabel("Readingale, reading")
            case .asleep: Image(nsImage: Bird.menuBarAsleep).accessibilityLabel("Readingale, asleep")
            case .ready, .paused: Image(nsImage: Bird.menuBarReady).accessibilityLabel("Readingale")
            }
        }
        .menuBarExtraStyle(.window)
    }
}
