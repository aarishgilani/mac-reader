import SwiftUI

struct Panel: View {
    @ObservedObject var reader: Reader
    @ObservedObject var updates: Updates

    var body: some View {
        VStack(spacing: 0) {
            Stage(mood: reader.mood, title: title, text: reader.sentence.isEmpty ? reader.status : reader.sentence,
                  place: reader.place, pagesTurned: reader.pagesTurned,
                  plumage: reader.voice?.plumage ?? .yellow, loudness: reader.loudness)
            controls
        }
        .frame(width: 330)
        // Once it has been seen asleep, it wakes up.
        .onDisappear { reader.wake() }
    }

    private var title: String {
        switch reader.mood {
        case .ready: return "Ready"
        case .reading: return reader.status
        case .paused: return "Paused"
        case .asleep: return "Asleep"
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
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

            if updates.isAvailable {
                Toggle("Check for updates every day", isOn: $updates.checksAutomatically)
            }

            Divider()
            HStack {
                Button("Quit Readingale") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.plain)
                Spacer()
                if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                    Text("Version \(version)").foregroundStyle(.secondary)
                }
                if updates.isAvailable {
                    Button(updates.waiting.map { "Update to \($0)" } ?? "Check now") { updates.check() }
                }
            }
        }
        .tint(.cloth)
        .padding(16)
    }
}
