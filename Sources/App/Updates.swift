import Foundation
import Sparkle

/// Finds new versions and installs them with Sparkle. Every step shows in the menu, because a separate window can
/// open behind a full-screen book and never be seen.
@MainActor
final class Updates: NSObject, ObservableObject {
    enum Step: Equatable {
        case idle, checking, upToDate
        case available(version: String, notes: String)
        /// Part done, 0 to 1, when the size is known.
        case downloading(Double?)
        case installing
        case failed(String)

        var isBusy: Bool {
            switch self {
            case .checking, .downloading, .installing: return true
            case .idle, .upToDate, .available, .failed: return false
            }
        }
    }

    @Published private(set) var step = Step.idle { didSet { watch() } }
    @Published var checksAutomatically = false {
        didSet {
            guard let updater, updater.automaticallyChecksForUpdates != checksAutomatically else { return }
            updater.automaticallyChecksForUpdates = checksAutomatically
        }
    }

    private var updater: SPUUpdater?
    private var answer: ((SPUUserUpdateChoice) -> Void)?
    private var size: UInt64 = 0, received: UInt64 = 0
    private var watchdog: Task<Void, Never>?

    /// Only released copies carry the key. One built from source updates by building it again.
    var isAvailable: Bool { updater != nil }

    override init() {
        super.init()
        guard Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        self.updater = updater
        do {
            try updater.start()
        } catch {
            step = .failed(error.localizedDescription)
        }
        checksAutomatically = updater.automaticallyChecksForUpdates
    }

    /// For drawing the menu in tests.
    init(showing step: Step) {
        super.init()
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        self.step = step
    }

    /// Installs the update that was found, or looks for one.
    func proceed() {
        if let answer {
            self.answer = nil
            step = .downloading(nil)
            answer(.install)
        } else if let updater, !updater.sessionInProgress {
            step = .checking
            updater.checkForUpdates()
        } else {
            step = .failed("An earlier update is still running. Quit Readingale, open it again and retry.")
        }
    }

    /// Nothing may hang in silence: a step without progress for a minute counts as failed.
    private func watch() {
        watchdog?.cancel()
        guard step.isBusy else { return }
        watchdog = Task { [weak self] in
            try? await Task.sleep(for: .seconds(60))
            guard !Task.isCancelled else { return }
            self?.step = .failed("The update stopped responding.")
        }
    }
}

extension Updates: SPUUserDriver {
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) { step = .checking }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        answer = reply
        step = .available(version: appcastItem.displayVersionString, notes: appcastItem.itemDescription ?? "")
    }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        step = .upToDate
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        NSLog("Update failed: %@", String(describing: error))
        step = .failed(error.localizedDescription)
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        size = 0
        received = 0
        step = .downloading(nil)
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) { size = expectedContentLength }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        received += length
        step = .downloading(size > 0 ? min(Double(received) / Double(size), 1) : nil)
    }

    func showDownloadDidStartExtractingUpdate() { step = .installing }
    func showExtractionReceivedProgress(_ progress: Double) { step = .installing }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        step = .installing
        reply(.install)
    }

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {
        step = .installing
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }

    /// The session is over. A result stays on show.
    func dismissUpdateInstallation() {
        answer = nil
        switch step {
        case .upToDate, .failed: break
        default: step = .idle
        }
    }
}
