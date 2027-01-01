import SwiftUI

@main
struct ReadingaleApp: App {
    @StateObject private var reader: Reader
    @StateObject private var setup: Setup
    @StateObject private var updates = Updates()

    init() {
        // Without this, writing to a voice helper that has died would end the app.
        signal(SIGPIPE, SIG_IGN)
        let reader = Reader(), setup = Setup(reader: reader)
        _reader = StateObject(wrappedValue: reader)
        _setup = StateObject(wrappedValue: setup)
        // Runs once the app has finished starting.
        DispatchQueue.main.async { setup.openIfNeeded() }
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(reader: reader, updates: updates, setup: setup)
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
