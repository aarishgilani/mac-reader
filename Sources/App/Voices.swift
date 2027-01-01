import AVFoundation
import Foundation

struct Voice: Identifiable, Hashable {
    enum Engine { case neural, system }
    let id: String
    let name: String
    let engine: Engine

    static let neural = [
        ("af_heart", "Heart (US)"), ("af_bella", "Bella (US)"), ("af_nicole", "Nicole (US, soft)"),
        ("am_michael", "Michael (US)"), ("am_fenrir", "Fenrir (US)"),
        ("bf_emma", "Emma (UK)"), ("bm_george", "George (UK)"), ("bm_fable", "Fable (UK)"),
    ].map { Voice(id: $0.0, name: "\($0.1) – neural", engine: .neural) }

    /// Installed Apple voices, best quality first.
    static func system() -> [Voice] {
        let language = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        let all = AVSpeechSynthesisVoice.speechVoices().filter { !$0.voiceTraits.contains(.isNoveltyVoice) }
        let good = all.filter { $0.quality != .default }
        let list = good.isEmpty ? all.filter { $0.language.hasPrefix(language) } : good
        return list.sorted { ($0.quality.rawValue, $1.name) > ($1.quality.rawValue, $0.name) }
            .map { Voice(id: $0.identifier, name: "\($0.name) – \($0.language)", engine: .system) }
    }
}

@MainActor
protocol SpeechEngine: AnyObject {
    func prefetch(_ text: String, voice: Voice, speed: Double)
    /// Returns when the text has been spoken, or straight after `stop()`.
    func speak(_ text: String, voice: Voice, speed: Double) async throws
    func pause()
    func resume()
    func stop()
    /// How loud the voice is now, 0 to 1.
    func loudness(at time: Date) -> Double
}

/// Apple's built-in voices.
@MainActor
final class SystemSpeech: NSObject, SpeechEngine, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var waiting: CheckedContinuation<Void, Never>?
    private var current: AVSpeechUtterance?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func prefetch(_ text: String, voice: Voice, speed: Double) {}

    func speak(_ text: String, voice: Voice, speed: Double) async throws {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice.id)
        // 0.5 is normal speed on Apple's 0...1 scale, which climbs steeply.
        utterance.rate = Float(min(max(0.5 + (speed - 1) * 0.2, 0.3), 0.7))
        await withCheckedContinuation { continuation in
            waiting = continuation
            current = utterance
            synthesizer.speak(utterance)
        }
    }

    func pause() { synthesizer.pauseSpeaking(at: .immediate) }
    func resume() { synthesizer.continueSpeaking() }
    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        done()
    }

    /// Apple's voices do not report their level, so this only looks like talking.
    func loudness(at time: Date) -> Double {
        guard synthesizer.isSpeaking && !synthesizer.isPaused else { return 0 }
        let t = time.timeIntervalSinceReferenceDate
        return min(max(sin(t * 17) * 0.5 + sin(t * 7.3) * 0.4 + 0.3, 0), 1)
    }

    private func done() {
        waiting?.resume()
        waiting = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if utterance === self.current { self.done() }
        }
    }
}

/// The offline neural voice: a helper process makes the audio, this plays it.
@MainActor
final class NeuralSpeech: NSObject, SpeechEngine, AVAudioPlayerDelegate {
    private struct Key: Hashable { let text: String, voice: String, speed: Double }
    private struct Reply: Decodable { let ready: Bool?, id: Int?, path: String?, error: String? }

    static let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Readingale")
    /// Scripts travel inside the app, so an update always brings matching ones.
    static let scripts = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/voice")
    private static let python = folder.appendingPathComponent("venv/bin/python")
    static var isInstalled: Bool {
        FileManager.default.isExecutableFile(atPath: python.path)
            && FileManager.default.fileExists(atPath: folder.appendingPathComponent("installed").path)
    }

    private var process: Process?
    private var input: FileHandle?
    private var nextID = 0
    private var requests: [Int: CheckedContinuation<Data, Error>] = [:]
    private var audio: [Key: Task<Data, Error>] = [:]
    private var player: AVAudioPlayer?
    private var waiting: CheckedContinuation<Void, Never>?
    private var paused = false

    func prefetch(_ text: String, voice: Voice, speed: Double) {
        _ = task(for: Key(text: text, voice: voice.id, speed: speed))
    }

    func speak(_ text: String, voice: Voice, speed: Double) async throws {
        let key = Key(text: text, voice: voice.id, speed: speed)
        defer { audio[key] = nil }
        let data = try await task(for: key).value
        try Task.checkCancellation()
        let player = try AVAudioPlayer(data: data)
        player.delegate = self
        player.isMeteringEnabled = true
        self.player = player
        await withCheckedContinuation { continuation in
            waiting = continuation
            // Pause may have been pressed while the audio was being made.
            if paused { player.prepareToPlay() } else if !player.play() { done() }
        }
    }

    func pause() { paused = true; player?.pause() }
    func resume() { paused = false; player?.play() }
    func stop() {
        paused = false
        player?.stop()
        player = nil
        audio.removeAll()
        send(["clear": true])
        failRequests(CancellationError())
        done()
    }

    func loudness(at time: Date) -> Double {
        guard let player, player.isPlaying else { return 0 }
        player.updateMeters()
        // Speech runs from about -40 dB in the gaps to -15 dB at its loudest.
        return min(max((Double(player.averagePower(forChannel: 0)) + 40) / 25, 0), 1)
    }

    private func done() {
        waiting?.resume()
        waiting = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard player === self.player else { return }   // left over from before stop()
            self.player = nil
            self.done()
        }
    }

    // MARK: Helper process

    private func task(for key: Key) -> Task<Data, Error> {
        if let existing = audio[key] { return existing }
        let task = Task { try await self.request(key) }
        audio[key] = task
        return task
    }

    private func request(_ key: Key) async throws -> Data {
        try launchIfNeeded()
        nextID += 1
        let id = nextID
        return try await withCheckedThrowingContinuation { continuation in
            requests[id] = continuation
            send(["id": id, "text": key.text, "voice": key.voice, "speed": key.speed])
        }
    }

    private func send(_ message: [String: Any]) {
        guard let input, let data = try? JSONSerialization.data(withJSONObject: message) else { return }
        try? input.write(contentsOf: data + Data([10]))
    }

    private func failRequests(_ error: Error) {
        let failed = requests.values
        requests.removeAll()
        failed.forEach { $0.resume(throwing: error) }
    }

    private func launchIfNeeded() throws {
        if process?.isRunning == true { return }
        let process = Process(), stdin = Pipe(), stdout = Pipe()
        process.executableURL = Self.python
        process.arguments = ["-B", Self.scripts.appendingPathComponent("voice_server.py").path,
                             Self.folder.appendingPathComponent("model").path]
        process.standardInput = stdin
        process.standardOutput = stdout
        let log = Self.folder.appendingPathComponent("voice.log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        process.standardError = try? FileHandle(forWritingTo: log)
        process.terminationHandler = { ended in
            Task { @MainActor in
                guard self.process === ended else { return }
                self.process = nil
                self.input = nil
                self.failRequests(ReaderError.voice("The neural voice stopped working. Details: \(log.path)"))
            }
        }
        try process.run()
        self.process = process
        input = stdin.fileHandleForWriting

        let output = stdout.fileHandleForReading
        Thread.detachNewThread {
            var buffer = Data()
            while true {
                let chunk = output.availableData
                if chunk.isEmpty { break }
                buffer.append(chunk)
                while let newline = buffer.firstIndex(of: 10) {
                    let line = Data(buffer[buffer.startIndex..<newline])
                    buffer = Data(buffer[buffer.index(after: newline)...])
                    if let reply = try? JSONDecoder().decode(Reply.self, from: line) {
                        Task { @MainActor in self.receive(reply) }
                    }
                }
            }
        }
    }

    private func receive(_ reply: Reply) {
        guard let id = reply.id else { return }
        let data = reply.path.flatMap { path -> Data? in
            defer { try? FileManager.default.removeItem(atPath: path) }
            return try? Data(contentsOf: URL(fileURLWithPath: path))
        }
        guard let request = requests.removeValue(forKey: id) else { return }   // cancelled meanwhile
        if let data {
            request.resume(returning: data)
        } else {
            request.resume(throwing: ReaderError.voice(reply.error ?? "The neural voice gave no audio."))
        }
    }
}

/// Downloads the neural voice, for people who installed the app without it.
enum VoiceInstaller {
    static var isSupported: Bool {
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }

    static func run(progress: @escaping @MainActor (String) -> Void) async throws {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [await NeuralSpeech.scripts.appendingPathComponent("install_voice.sh").path]
        process.standardOutput = output
        process.standardError = output
        try process.run()
        var last = "The voice could not be installed."
        for try await line in output.fileHandleForReading.bytes.lines {
            last = line
            await progress(line)
        }
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw ReaderError.voice(last) }
    }
}
