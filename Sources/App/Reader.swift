import AppKit
import Combine
import Foundation

/// The main loop: capture, recognise, speak, turn the page, repeat.
@MainActor
final class Reader: ObservableObject {
    enum State { case idle, reading, paused }

    @Published private(set) var state = State.idle
    @Published private(set) var status = "Open a book, then press Read."
    @Published private(set) var sentence = ""
    @Published private(set) var place = Place()
    @Published private(set) var pagesTurned = 0
    /// True from when the sleep timer ends until the panel has been looked at.
    @Published private(set) var fellAsleep = false
    @Published var voiceID: String { didSet { UserDefaults.standard.set(voiceID, forKey: "voice") } }
    @Published var speed: Double { didSet { UserDefaults.standard.set(speed, forKey: "speed") } }
    /// Seconds of silence between sentences.
    @Published var sentencePause: Double { didSet { UserDefaults.standard.set(sentencePause, forKey: "sentencePause") } }
    @Published var turnsPages: Bool { didSet { UserDefaults.standard.set(turnsPages, forKey: "turnsPages") } }
    /// Shows the bird on the book, standing on the sentence being read.
    @Published var birdOnPage: Bool {
        didSet {
            UserDefaults.standard.set(birdOnPage, forKey: "birdOnPage")
            pageBird.isOn = birdOnPage
        }
    }
    /// Stops the reading after this long. Zero means off; it goes back to off whenever reading ends.
    @Published var sleepMinutes = 0 {
        didSet {
            sleepTimer.minutes = sleepMinutes
            sleepMinutesLeft = sleepMinutes
        }
    }
    @Published private(set) var sleepMinutesLeft = 0
    @Published private(set) var voices: [Voice]
    @Published private(set) var canAddVoice = VoiceInstaller.isSupported && !NeuralSpeech.isInstalled
    /// Set while the natural voice is downloading.
    @Published private(set) var installProgress: String?
    @Published private(set) var installError: String?

    /// Called each time reading a book or window starts.
    var onStart: () -> Void = {}

    private let neural = NeuralSpeech()
    private let system = SystemSpeech()
    private var task: Task<Void, Never>?
    private var activity: NSObjectProtocol?
    private var failures = 0
    private var sleepTimer = SleepTimer()
    private var clock: Task<Void, Never>?

    /// The page as last looked at, to find the sentences on it.
    private struct PageView {
        let source: Source, target: Target, thumbnail: Thumbnail, margins: Set<String>
        var finder: SentenceFinder
    }
    private let pageBird = PageBird()
    private var pageView: PageView?
    /// The sentences of this page up to the current one.
    private var said: [String] = []
    private var watch: Task<Void, Never>?

    init() {
        let voices = Self.availableVoices()
        let defaults = UserDefaults.standard
        let saved = defaults.string(forKey: "voice")
        self.voices = voices
        voiceID = voices.first { $0.id == saved }?.id ?? voices.first?.id ?? ""
        speed = defaults.object(forKey: "speed") as? Double ?? 1.0
        sentencePause = defaults.object(forKey: "sentencePause") as? Double ?? 0.1
        turnsPages = defaults.object(forKey: "turnsPages") as? Bool ?? true
        birdOnPage = defaults.bool(forKey: "birdOnPage")
        pageBird.isOn = birdOnPage
        pageBird.look = { [unowned self] in
            .init(mood: mood, plumage: voice?.plumage ?? .yellow, loudness: loudness(at: Date()))
        }
    }

    private static func availableVoices() -> [Voice] {
        (NeuralSpeech.isInstalled ? Voice.neural : []) + Voice.system()
    }

    func addNaturalVoice() {
        guard installProgress == nil else { return }
        installProgress = "Starting..."
        installError = nil
        Task {
            do {
                try await VoiceInstaller.run { self.installProgress = $0 }
                voices = Self.availableVoices()
                voiceID = Voice.neural[0].id
                canAddVoice = false
                if state == .idle { status = "The natural voice is ready." }
            } catch {
                installError = error.localizedDescription
                if state == .idle { status = error.localizedDescription }
            }
            installProgress = nil
        }
    }

    var voice: Voice? { voices.first { $0.id == voiceID } }
    private func engine(for voice: Voice) -> SpeechEngine { voice.engine == .neural ? neural : system }

    var mood: Mood {
        switch state {
        case .reading: return .reading
        case .paused: return .paused
        case .idle: return fellAsleep ? .asleep : .ready
        }
    }

    /// How loud the voice is now, 0 to 1, for the bird's beak.
    func loudness(at time: Date) -> Double {
        voice.map { engine(for: $0).loudness(at: time) } ?? 0
    }

    func wake() {
        guard fellAsleep else { return }
        fellAsleep = false
        closePage()
    }

    // MARK: Controls

    func start(_ source: Source) {
        stop()
        guard Permissions.canSee else {
            Permissions.askToSee()
            status = "Allow Readingale under System Settings → Privacy & Security → Screen Recording, then quit and reopen it."
            return
        }
        // Ask now, but read the first page regardless; a refusal is explained when the turn fails.
        if source == .books && turnsPages { _ = Permissions.canControlBooks(ask: true) }
        begin { try await self.run(source) }
    }

    /// Reads one sentence, to try out the voice.
    func readAloud(_ text: String) {
        stop()
        begin {
            self.failures = 2   // there is no next sentence to skip to, so report the first failure
            try await self.speak([text])
            return "That was its first sentence."
        }
    }

    private func begin(_ work: @escaping () async throws -> String) {
        state = .reading
        place = Place()
        fellAsleep = false
        closePage()
        failures = 0
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled],
                                                         reason: "Reading aloud")
        clock = Task {
            while (try? await Task.sleep(for: .seconds(1))) != nil {
                if self.state == .reading { self.tickSleepTimer() }
            }
        }
        task = Task {
            var message = "Finished.", timerEnded = false
            do {
                message = try await work()
            } catch {
                message = error.localizedDescription
                if case ReaderError.sleepTimer = error { timerEnded = true }
            }
            // After stop(), a newer session may already own the state.
            if !Task.isCancelled {
                self.finish(message, asleep: timerEnded)
            }
        }
    }

    func stop() {
        guard state != .idle else { return }
        task?.cancel()
        neural.stop()
        system.stop()
        finish("Stopped.")
    }

    func togglePause() {
        switch state {
        case .reading:
            state = .paused
            neural.pause()
            system.pause()
        case .paused:
            state = .reading
            neural.resume()
            system.resume()
        case .idle:
            break
        }
    }

    private func tickSleepTimer() {
        sleepTimer.tick()
        // Only publish a change, so the open menu is not redrawn every second.
        if sleepMinutesLeft != sleepTimer.minutesLeft { sleepMinutesLeft = sleepTimer.minutesLeft }
    }

    private func finish(_ message: String, asleep: Bool = false) {
        task = nil
        clock?.cancel()
        clock = nil
        sleepMinutes = 0
        state = .idle
        fellAsleep = asleep
        // Asleep, the bird stays on the last sentence, so you can find your place.
        if !asleep { closePage() }
        status = message
        sentence = ""
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }

    // MARK: Reading

    private func run(_ source: Source) async throws -> String {
        var target = try await Screen.findTarget(source)
        var narration = Narration()
        var margins: Set<String> = []
        var emptyPages = 0, pagesRead = 0
        status = "Reading \(target.title ?? "page")"
        var page = try await snapshot(target)
        onStart()

        while true {
            let text = PageParser.parse(page.lines, windowTitle: target.title,
                                        previousMargins: margins, isWord: Self.isWord)
            openPage(PageView(source: source, target: target, thumbnail: page.thumbnail, margins: margins,
                              finder: SentenceFinder(text.lines)))
            margins = text.margins
            emptyPages = text.blocks.isEmpty ? emptyPages + 1 : 0
            if source == .frontWindow || !turnsPages {
                if text.blocks.isEmpty { throw ReaderError.noText }
                try await speak(narration.sentences(for: text, isWord: Self.isWord) + narration.finish())
                return "Finished this page."
            }
            // Covers and pictures are fine; a long run of them means something is wrong.
            if emptyPages > 8 { throw ReaderError.noText }

            try await speak(narration.sentences(for: text, isWord: Self.isWord))
            pagesRead += 1
            try await checkpoint()
            target = try await Screen.findTarget(source, windowID: target.window.windowID)
            // The bird flies off while the page turns.
            let current = pageView
            pageView = nil
            pageBird.leave()
            guard let next = try await turnPage(target, from: page) else {
                pageView = current
                try await speak(narration.finish())
                if !Permissions.canControlBooks() { return Permissions.controlHelp }
                return pagesRead == 1
                    ? "The page did not turn. In Books, check the book is in page view, not scrolling view."
                    : "Reached the last page."
            }
            page = next
            place = Place()
            pagesTurned += 1
        }
    }

    private func speak(_ sentences: [String]) async throws {
        for (index, text) in sentences.enumerated() {
            try await checkpoint()
            guard let voice else { throw ReaderError.voice("No voice is installed.") }
            let engine = self.engine(for: voice), speed = self.speed
            // Queue this sentence first, then the next few, so there are no gaps.
            for upcoming in sentences[index..<min(index + 4, sentences.count)] {
                engine.prefetch(upcoming, voice: voice, speed: speed)
            }
            sentence = text
            place = Place(index: index, count: sentences.count)
            said.append(text)
            perch(pageView?.finder.find(text))
            do {
                try await engine.speak(text, voice: voice, speed: speed)
                failures = 0
            } catch let error as ReaderError {
                // Skip an unpronounceable sentence, but give up if it keeps happening.
                failures += 1
                if failures == 3 { throw error }
            }
            try Task.checkCancellation()
            // Turning the page makes its own gap, so none is added after the last sentence.
            if index < sentences.count - 1 && sentencePause > 0 {
                try await Task.sleep(for: .seconds(sentencePause))
            }
        }
    }

    /// Runs before every sentence and page turn: waits while paused, and ends the reading when the sleep timer is up.
    private func checkpoint() async throws {
        while state == .paused { try await Task.sleep(for: .milliseconds(100)) }
        try Task.checkCancellation()
        if sleepTimer.isUp {
            neural.stop()   // drop the sentences queued ahead
            throw ReaderError.sleepTimer
        }
    }

    // MARK: The bird on the page

    private func openPage(_ page: PageView) {
        pageView = page
        said = []
        guard watch == nil else { return }
        watch = Task {
            while (try? await Task.sleep(for: .seconds(1))) != nil {
                if birdOnPage, let page = pageView { try? await lookAgain(at: page) }
            }
        }
    }

    private func closePage() {
        watch?.cancel()
        watch = nil
        pageView = nil
        pageBird.leave()
    }

    private func perch(_ spot: Spot?) {
        guard let spot, let pageView else { return pageBird.leave() }
        pageBird.stand(on: spot, window: pageView.target.window.windowID, size: pageView.target.window.frame.size)
    }

    /// Finds the sentence again after you resize the window, change the text or turn a page yourself.
    private func lookAgain(at page: PageView) async throws {
        // Nothing changes by itself, so don't take pictures of a book nobody is touching.
        let sinceInput = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        guard sinceInput < 3 || pageBird.isOutOfDate else { return }
        let target = try await Screen.findTarget(page.source, windowID: page.target.window.windowID)
        guard target.window.windowID == page.target.window.windowID else { return }
        let image = try await Screen.capture(target), thumbnail = try Screen.thumbnail(image)
        guard thumbnail.differs(from: page.thumbnail) || target.window.frame.size != page.target.window.frame.size else { return }
        let text = PageParser.parse(try await Screen.recognise(image), windowTitle: target.title,
                                    previousMargins: page.margins, isWord: Self.isWord)
        // The reading may have moved on to another page, or stopped, in the meantime.
        guard !Task.isCancelled, let now = pageView, now.thumbnail.pixels == page.thumbnail.pixels else { return }
        var finder = SentenceFinder(text.lines), spot: Spot?
        for sentence in said { spot = finder.find(sentence) }
        pageView = PageView(source: page.source, target: target, thumbnail: thumbnail, margins: page.margins, finder: finder)
        perch(spot)
    }

    private func snapshot(_ target: Target) async throws -> PageShot {
        let image = try await Screen.capture(target)
        return PageShot(thumbnail: try Screen.thumbnail(image), lines: try await Screen.recognise(image))
    }

    /// Returns the new page, or nil when the book did not move.
    private func turnPage(_ target: Target, from old: PageShot) async throws -> PageShot? {
        for attempt in 1...2 {
            // First try quietly in the background; bring Books forward only if that fails.
            if attempt == 2 {
                PageTurner.focus(target)
                try await Task.sleep(for: .milliseconds(400))
            }
            if attempt == 2 || !PageTurner.chooseNextPageMenu(target) { PageTurner.pressNext(target) }
            try await waitForNewPage(target, old: old.thumbnail)
            let new = try await snapshot(target)
            if new.isNewPage(after: old) { return new }
        }
        return nil
    }

    /// Waits until the picture has changed and the turning animation has settled.
    private func waitForNewPage(_ target: Target, old: Thumbnail) async throws {
        var previous = old
        for _ in 0..<14 {
            try await Task.sleep(for: .milliseconds(150))
            let current = try Screen.thumbnail(try await Screen.capture(target))
            if current.differs(from: old) && !current.differs(from: previous) { return }
            previous = current
        }
    }

    private static func isWord(_ word: String) -> Bool {
        NSSpellChecker.shared.checkSpelling(of: word, startingAt: 0).location == NSNotFound
    }
}
