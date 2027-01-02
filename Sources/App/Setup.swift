import AppKit
import SwiftUI

/// The first launch: walks a new reader through the two permissions and the voice, and ends with the bird's first sentence.
@MainActor
final class Setup: NSObject, ObservableObject, NSWindowDelegate {
    enum Step { case move, see, reopen, turn, voice, hear, read }

    static let sentence = "It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife."

    @Published private(set) var step: Step
    @Published private(set) var isFinished = UserDefaults.standard.bool(forKey: "setUp") {
        didSet { UserDefaults.standard.set(isFinished, forKey: "setUp") }
    }
    @Published var wantsVoice = UserDefaults.standard.object(forKey: "wantsVoice") as? Bool ?? true {
        didSet { UserDefaults.standard.set(wantsVoice, forKey: "wantsVoice") }
    }

    /// macOS normally tells us when page turning is allowed. If it doesn't, reopening finds out.
    @Published private(set) var askedToTurn = false

    let reader: Reader, usage: Usage
    private var window: NSWindow?
    private var watch: Task<Void, Never>?
    private var askedToSee = false, usesAppleVoice = false, heard = false, triedVoice = false

    init(reader: Reader, usage: Usage, showing step: Step = .see) {
        self.reader = reader
        self.usage = usage
        self.step = step
    }

    // MARK: Window

    func openIfNeeded() {
        guard !isFinished else { return }
        let started = UserDefaults.standard.bool(forKey: "setUpStarted")
        if !started && Permissions.canSee && Permissions.canControlBooks() {
            isFinished = true   // set up before this window existed
        } else {
            open()
        }
    }

    func open() {
        UserDefaults.standard.set(true, forKey: "setUpStarted")
        refresh()
        if window == nil {
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: SetupView.size),
                                  styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            window.title = "Welcome to Readingale"
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.appearance = NSAppearance(named: .aqua)
            window.isReleasedWhenClosed = false
            window.isMovableByWindowBackground = true
            // Comes to the desktop in use, and over a full-screen app, so it can't open out of sight.
            window.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
            let content = NSHostingView(rootView: SetupView(setup: self, reader: reader, usage: usage))
            content.safeAreaRegions = []   // the red runs up behind the title bar
            window.contentView = content
            window.delegate = self
            window.center()
            self.window = window
            // When System Settings is left or closed, macOS may bring another app forward over this window.
            for name in [NSWorkspace.didDeactivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
                NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(appLeft), name: name, object: nil)
            }
        }
        comeForward()
        watch?.cancel()
        watch = Task {
            while (try? await Task.sleep(for: .milliseconds(500))) != nil { self.refresh() }
        }
    }

    private func comeForward() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }

    @objc private func appLeft(_ note: Notification) {
        let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        guard app?.bundleIdentifier == "com.apple.systempreferences", window?.isVisible == true, !isFinished else { return }
        Task {
            // Let whatever comes forward next do so first, or it would land on top.
            try? await Task.sleep(for: .milliseconds(400))
            window?.orderFrontRegardless()
        }
    }

    func windowWillClose(_ notification: Notification) {
        watch?.cancel()
        watch = nil
    }

    // MARK: Steps

    private func refresh() {
        let next = nextStep()
        if next == .turn || next == .voice, wantsVoice, !triedVoice { downloadVoice() }
        guard next != step else { return }
        // A permission has just been given in System Settings, so carry on here.
        if step == .turn || step == .see || step == .reopen { comeForward() }
        step = next
        if step == .read { isFinished = true }
    }

    private func nextStep() -> Step {
        if Self.isMisplaced { return .move }
        if !Permissions.canSee { return askedToSee ? .reopen : .see }
        if reader.turnsPages && !Permissions.canControlBooks() { return .turn }
        if heard { return .read }
        return reader.canAddVoice && !usesAppleVoice ? .voice : .hear
    }

    /// Opened from the disk image or Downloads. macOS would forget the permissions, and updates could not be installed.
    private static var isMisplaced: Bool {
        let path = Bundle.main.bundlePath
        return path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/")
    }

    func askToSee() {
        Permissions.askToSee()
        showListUnlessAsking("Privacy_ScreenCapture")
        askedToSee = true
        refresh()
    }

    func askToTurn() {
        _ = Permissions.canControlBooks(ask: true)
        askedToTurn = true
        showListUnlessAsking(Permissions.limitsControlToApps ? nil : "Privacy_Accessibility")
    }

    /// macOS asks with a message that opens the list itself, but only the first time. After that, open the list here.
    private func showListUnlessAsking(_ list: String?) {
        Task {
            try? await Task.sleep(for: .seconds(1))
            if !Permissions.isAsking { Permissions.openSettings(list) }
        }
    }

    func skipTurning() {
        reader.turnsPages = false
        refresh()
    }

    func downloadVoice() {
        triedVoice = true
        if reader.canAddVoice { reader.addNaturalVoice() }
    }

    func useAppleVoice() {
        usesAppleVoice = true
        refresh()
    }

    func hear() {
        reader.readAloud(Self.sentence)
        heard = true
        refresh()
    }

    func openBooks() {
        if let books = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Screen.booksID) {
            NSWorkspace.shared.openApplication(at: books, configuration: .init())
        }
        window?.close()
    }

    /// macOS applies Screen Recording when the app starts, so start it again.
    func reopen() {
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = ["-c", "while kill -0 $0 2>/dev/null; do sleep 0.2; done; open \"$1\"",
                            "\(ProcessInfo.processInfo.processIdentifier)", Bundle.main.bundlePath]
        guard (try? helper.run()) != nil else { return }
        quit()
    }

    func quit() { NSApp.terminate(nil) }
}

struct SetupView: View {
    static let size = CGSize(width: 704, height: 556)

    @ObservedObject var setup: Setup
    @ObservedObject var reader: Reader
    @ObservedObject var usage: Usage

    var body: some View {
        VStack(spacing: 0) {
            Wire(perch: perch, plumage: reader.voice?.plumage ?? .yellow, isReading: reader.state == .reading, loudness: reader.loudness)
            instructions
            Divider().padding(.horizontal, 32)
            firstSentence
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(.white)
        .foregroundStyle(Color.ink)
        .tint(.cloth)
        .ignoresSafeArea()
    }

    private var perch: Int {
        switch setup.step {
        case .move, .see, .reopen: return 0
        case .turn: return 1
        case .voice, .hear, .read: return 2
        }
    }

    // MARK: What to do now

    private struct Action { let name: String, run: () -> Void }

    private var instructions: some View {
        let (title, text, main, others) = content
        return VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 26, weight: .semibold, design: .serif)).accessibilityAddTraits(.isHeader)
            Text(text).font(.system(size: 15)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 16) {
                Button(main.name, action: main.run).buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                ForEach(others, id: \.name) { Button($0.name, action: $0.run) }
            }
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 22, leading: 32, bottom: 22, trailing: 32))
        .frame(height: 192)
    }

    private var content: (String, String, Action, [Action]) {
        let appleVoice = Action(name: "Start with an Apple voice", run: setup.useAppleVoice)
        switch setup.step {
        case .move:
            return ("Move it to Applications first",
                    "Readingale is running from the disk image or your Downloads folder, where macOS won't remember its permissions. Quit, drag Readingale into Applications, and open it from there.",
                    Action(name: "Quit Readingale", run: setup.quit), [])
        case .see:
            return ("Let it see the page",
                    "When macOS asks about Screen Recording, click Open System Settings and turn on Readingale in the list. It takes pictures of the window it is reading and nothing else, and doesn't keep them.",
                    Action(name: "Allow Screen Recording", run: setup.askToSee), [])
        case .reopen:
            return ("Now reopen Readingale",
                    "Once Readingale is turned on in the list, it has to start again before macOS lets it see. This window comes back by itself.",
                    Action(name: "Reopen Readingale", run: setup.reopen), [Action(name: "Show the list again", run: setup.askToSee)])
        case .turn:
            return ("Let it turn the page",
                    Permissions.limitsControlToApps
                        ? "In Privacy & Security, open System & App Protection Override and click +. Add Readingale, pick Choose Apps, and add only Books."
                        : "When macOS asks about Accessibility, click Open System Settings and turn on Readingale in the list. It uses this only to turn pages in Books.",
                    Action(name: Permissions.limitsControlToApps ? "Open Privacy & Security" : "Allow Accessibility", run: setup.askToTurn),
                    [Action(name: "I'll turn them myself", run: setup.skipTurning)]
                        + (setup.askedToTurn ? [Action(name: "Already on? Reopen Readingale", run: setup.reopen)] : []))
        case .voice:
            if reader.installProgress != nil {
                return ("Let it find its voice",
                        "The sentence below fills in as the voice arrives. If you don't want to wait, start with an Apple voice and the natural one takes over when it is ready.",
                        appleVoice, [])
            }
            if let error = reader.installError {
                return ("The voice didn't arrive", error, Action(name: "Try again", run: setup.downloadVoice), [appleVoice])
            }
            return ("Let it find its voice",
                    "The natural voice is a download of about 350 MB. After that it works without the internet. Apple's own voices need no download.",
                    Action(name: "Download the voice", run: setup.downloadVoice), [appleVoice])
        case .hear:
            return ("It has its voice", "Everything is in place. This is the first sentence it will read to you.",
                    Action(name: "Hear the first sentence", run: setup.hear), [])
        case .read:
            return ("Open a book and press Read",
                    "The bird lives in your menu bar, at the top right of the screen. Open a book in page view, click the bird, and press Read Apple Books.",
                    Action(name: "Open Apple Books", run: setup.openBooks), [Action(name: "Hear it again", run: setup.hear)])
        }
    }

    // MARK: The sentence that fills in with the voice

    private var part: Double {
        reader.canAddVoice ? reader.installProgress.flatMap(VoiceProgress.part) ?? 0 : 1
    }

    private var firstSentence: some View {
        let words = Setup.sentence.split(separator: " ")
        let split = Int(Double(words.count) * part)
        return VStack(alignment: .leading, spacing: 10) {
            (Text(words[..<split].map { $0 + " " }.joined()).foregroundColor(.ink)
                + Text(words[split...].joined(separator: " ")).foregroundColor(Color(hex: 0x7D6B64)))
                .font(.system(size: 21, design: .serif))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Setup.sentence)
            Group {
                if (setup.step == .see || setup.step == .reopen) && reader.canAddVoice {
                    Toggle("Then download the natural voice, about 350 MB", isOn: $setup.wantsVoice)
                } else {
                    Text(status).monospacedDigit()
                }
                if usage.isAvailable && (setup.step == .see || setup.step == .reopen) {
                    Toggle("Share anonymous counts of opens, updates and reading starts, never what you read", isOn: $usage.isShared)
                }
            }
            .font(.system(size: 14))
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 20, leading: 32, bottom: 0, trailing: 32))
        .frame(height: 151)
    }

    private var status: String {
        if let progress = reader.installProgress { return progress }
        if setup.step == .read { return reader.state == .idle ? reader.status : "" }
        if !VoiceInstaller.isSupported { return "This Mac uses Apple's voices. The natural ones need Apple silicon." }
        return reader.canAddVoice ? "" : "The natural voice is ready."
    }
}

/// The bird on a wire with three perches, one for each thing to set up.
private struct Wire: View {
    let perch: Int
    let plumage: Plumage
    let isReading: Bool
    let loudness: (Date) -> Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let names = ["See the page", "Turn the page", "Find its voice"]
    private static let feet = [CGPoint(x: 117, y: 149), CGPoint(x: 352, y: 145), CGPoint(x: 587, y: 138)]
    private static let birdWidth = 150.0

    private var line: Path {
        Path { path in
            path.move(to: CGPoint(x: -4, y: 138))
            path.addQuadCurve(to: CGPoint(x: 352, y: 144), control: CGPoint(x: 176, y: 158))
            path.addQuadCurve(to: CGPoint(x: 708, y: 134), control: CGPoint(x: 528, y: 130))
        }
    }

    var body: some View {
        let spot = Self.feet[perch], scale = Self.birdWidth / Bird.width
        ZStack(alignment: .topLeading) {
            Color.cloth
            line.stroke(Color(hex: 0x7D140E), lineWidth: 7)
            line.trim(from: 0, to: [0.195, 0.525, 1][perch]).stroke(Plumage.yellow.body, lineWidth: 7)
            ForEach(0..<3) { index in
                Text(Self.names[index] + (index < perch ? " ✓" : ""))
                    .font(.system(size: 15, weight: index == perch ? .semibold : .regular))
                    .foregroundStyle(.white)
                    .frame(width: 220)
                    .offset(x: Self.feet[index].x - 110, y: 168)
                    .accessibilityLabel("\(Self.names[index]), \(index < perch ? "done" : index == perch ? "now" : "next")")
            }
            TimelineView(.animation(minimumInterval: 0.08, paused: !isReading)) { time in
                Bird(plumage: plumage, beak: !isReading ? 0 : reduceMotion ? 0.6 : loudness(time.date), width: Self.birdWidth)
            }
            .keyframeAnimator(initialValue: 0.0, trigger: perch) { view, lift in
                view.offset(y: lift)
            } keyframes: { _ in
                CubicKeyframe(reduceMotion ? 0 : -30, duration: 0.3)
                CubicKeyframe(0, duration: 0.35)
            }
            .offset(x: spot.x - Bird.feet.x * scale, y: spot.y - Bird.feet.y * scale)
        }
        .frame(height: 212)
        .clipped()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.65), value: perch)
    }
}
