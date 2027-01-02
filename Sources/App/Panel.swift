import SwiftUI

struct Panel: View {
    @ObservedObject var reader: Reader
    @ObservedObject var updates: Updates
    @ObservedObject var setup: Setup
    @ObservedObject var usage: Usage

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
            if !setup.isFinished {
                Button("Finish setting up") { setup.open() }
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

            Choice("Voice", selection: $reader.voiceID, options: reader.voices.map { ($0.id, $0.name) })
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
                Choice("Sleep timer", selection: $reader.sleepMinutes,
                       options: [(0, "Off")] + SleepTimer.choices.map { ($0, "\($0) min") })
                if reader.sleepMinutes > 0 && reader.state != .idle {
                    Text("\(reader.sleepMinutesLeft) min left").monospacedDigit().foregroundStyle(.secondary)
                }
            }
            .help("Stops at the end of a sentence when the time is up")
            Toggle("Turn pages automatically", isOn: $reader.turnsPages)
            Toggle("Show the bird on the page", isOn: $reader.birdOnPage)
                .help("It stands on the sentence being read")

            if updates.isAvailable {
                Toggle("Check for updates every day", isOn: $updates.checksAutomatically)
            }
            if usage.isAvailable {
                Toggle("Share anonymous use counts", isOn: $usage.isShared)
                    .help("Counts app opens, updates and reading starts. Never what you read.")
            }

            Divider()
            if updates.isAvailable { UpdateStatus(step: updates.step) }
            HStack {
                Text("Version \(Self.version)").foregroundStyle(.secondary)
                Spacer()
                if updates.isAvailable && !updates.step.isBusy {
                    if case .available = updates.step {
                        Button("Update") { updates.proceed() }.buttonStyle(.borderedProminent)
                    } else {
                        Button("Check now") { updates.proceed() }
                    }
                }
            }
            HStack {
                Link("Report a problem", destination: Self.report)
                Spacer()
                Button("Quit Readingale") { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.plain)
            }
        }
        .tint(.cloth)
        .padding(16)
    }

    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    /// A form on GitHub, with the versions filled in for the reader to check before sending.
    private static var report: URL {
        let system = ProcessInfo.processInfo.operatingSystemVersion
        var page = URLComponents(string: "https://github.com/aarishgilani/mac-reader/issues/new")!
        page.queryItems = [URLQueryItem(name: "template", value: "problem.yml"), URLQueryItem(name: "version", value: version),
                           URLQueryItem(name: "macos", value: "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)")]
        return page.url!
    }
}

/// A drop-down drawn in the panel's own colours. The standard one can keep its light mode colours in dark mode,
/// which leaves black words on dark grey.
struct Choice<Value: Hashable>: View {
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    init(_ title: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.title = title
        _selection = selection
        self.options = options.map { (value: $0.0, name: $0.1) }
    }

    private var current: String { options.first { $0.value == selection }?.name ?? "" }

    var body: some View {
        HStack {
            Text(title).accessibilityHidden(true)
            Menu {
                Picker(title, selection: $selection) {
                    ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                HStack {
                    Text(current).lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.up.chevron.down").imageScale(.small).foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel(title)
            .accessibilityValue(current)
        }
    }
}

/// Says what the updater is doing, and what to do when it fails.
private struct UpdateStatus: View {
    let step: Updates.Step

    var body: some View {
        switch step {
        case .idle:
            EmptyView()
        case .checking:
            ProgressView { Text("Checking for updates…") }.progressViewStyle(.linear)
        case .upToDate:
            Text("You have the latest version.")
        case let .available(version, notes):
            VStack(alignment: .leading, spacing: 4) {
                Text("Version \(version) is ready").fontWeight(.semibold)
                if !notes.isEmpty {
                    Text(notes).foregroundStyle(.secondary).lineLimit(6).fixedSize(horizontal: false, vertical: true)
                }
            }
        case let .downloading(part):
            ProgressView(value: part) { Text("Downloading the update…") }
        case .installing:
            ProgressView { Text("Installing. Readingale will reopen by itself…") }.progressViewStyle(.linear)
        case let .failed(reason):
            VStack(alignment: .leading, spacing: 4) {
                Text("The update didn't work").fontWeight(.semibold)
                Text(reason).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Link("Download it from the website", destination: URL(string: "https://aarishgilani.github.io/mac-reader/#install")!)
            }
        }
    }
}
