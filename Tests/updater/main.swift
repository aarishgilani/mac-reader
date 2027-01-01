// Updates an installed app the way Sparkle does, answering yes to everything: updater-test <app> <feed address>
// Prints "updated", "nothing new" or "refused: <reason>".
import AppKit
import Sparkle

@MainActor final class Yes: NSObject, SPUUserDriver, SPUUpdaterDelegate {
    func end(_ text: String) { print(text); exit(0) }
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: false, sendSystemProfile: false))
    }
    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {}
    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        print("found \(appcastItem.displayVersionString): \(appcastItem.itemDescription ?? "")")
        reply(.install)
    }
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) { end("nothing new") }
    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) { end("refused: \(error.localizedDescription)") }
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) { reply(.install) }
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}
    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { end("updated") }
    func dismissUpdateInstallation() {}
    func feedURLString(for updater: SPUUpdater) -> String? { CommandLine.arguments[2] }
}

setvbuf(stdout, nil, _IOLBF, 0)
NSApplication.shared.setActivationPolicy(.accessory)
let app = Bundle(path: CommandLine.arguments[1])!
let yes = MainActor.assumeIsolated { Yes() }
let updater = MainActor.assumeIsolated { SPUUpdater(hostBundle: app, applicationBundle: app, userDriver: yes, delegate: yes) }
try updater.start()
updater.checkForUpdates()
DispatchQueue.main.asyncAfter(deadline: .now() + 90) { print("timed out"); exit(1) }
NSApplication.shared.run()
