import SwiftUI

@main
struct ReadingaleApp: App {
    @StateObject private var reader = Reader()

    init() {
        // Without this, writing to a voice helper that has died would end the app.
        signal(SIGPIPE, SIG_IGN)
    }

    var body: some Scene {
        MenuBarExtra {
            Panel(reader: reader)
        } label: {
            Image(systemName: reader.state == .reading ? "speaker.wave.2.fill" : "bird")
        }
        .menuBarExtraStyle(.window)
    }
}

struct Panel: View {
    @ObservedObject var reader: Reader

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(reader.status)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            if !reader.sentence.isEmpty {
                Text(reader.sentence)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
            }

            HStack {
                if reader.state == .idle {
                    Button("Read Apple Books") { reader.start(.books) }
                        .buttonStyle(.borderedProminent)
                    Button("Read front window") { reader.start(.frontWindow) }
                } else {
                    Button(reader.state == .paused ? "Resume" : "Pause") { reader.togglePause() }
                        .buttonStyle(.borderedProminent)
                    Button("Stop") { reader.stop() }
                }
            }

            Divider()
            Picker("Voice", selection: $reader.voiceID) {
                ForEach(reader.voices) { Text($0.name).tag($0.id) }
            }
            if let progress = reader.installProgress {
                Text(progress).foregroundStyle(.secondary)
            } else if reader.canAddVoice {
                Button("Add the natural voice (350 MB)") { reader.addNaturalVoice() }
            }
            HStack {
                Text("Speed")
                Slider(value: $reader.speed, in: 0.7...1.6, step: 0.1)
                    .accessibilityLabel("Speed")
                Text(String(format: "%.1f×", reader.speed)).monospacedDigit()
            }
            HStack {
                Text("Pause")
                Slider(value: $reader.sentencePause, in: 0...1, step: 0.05)
                    .accessibilityLabel("Pause between sentences")
                Text(String(format: "%.2f s", reader.sentencePause)).monospacedDigit()
            }
            .help("Silence between sentences")
            HStack {
                Picker("Sleep timer", selection: $reader.sleepMinutes) {
                    Text("Off").tag(0)
                    ForEach(SleepTimer.choices, id: \.self) { Text("\($0) min").tag($0) }
                }
                if reader.sleepMinutes > 0 && reader.state != .idle {
                    Text("\(reader.sleepMinutesLeft) min left").monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .help("Stops at the end of a sentence when the time is up")
            Toggle("Turn pages automatically", isOn: $reader.turnsPages)

            Divider()
            Button("Quit Readingale") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
        }
        .padding(16)
        .frame(width: 330)
    }
}
