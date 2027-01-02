import SwiftUI

@main
struct ReadingaleApp: App {
    @StateObject private var reader: Reader
    @StateObject private var setup: Setup
    @StateObject private var updates = Updates()
    @StateObject private var usage: Usage

    init() {
        // Without this, writing to a voice helper that has died would end the app.
        signal(SIGPIPE, SIG_IGN)
        let usage = Usage(), reader = Reader(), setup = Setup(reader: reader, usage: usage)
        reader.onStart = usage.startedReading
        _reader = StateObject(wrappedValue: reader)
        _setup = StateObject(wrappedValue: setup)
        _usage = StateObject(wrappedValue: usage)
        // Runs once the app has finished starting.
        DispatchQueue.main.async {
            setup.openIfNeeded()
            usage.appOpened()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(reader: reader, updates: updates, setup: setup, usage: usage)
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
