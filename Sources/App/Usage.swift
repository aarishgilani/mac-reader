import Foundation
import PostHog

/// Counts how often Readingale is opened, updated and starts reading, with PostHog. You can turn it off in the menu.
///
/// A random number stands for this copy of the app. Nothing about the book, the Mac or its owner is sent:
/// `allowed` lists everything that leaves with an event, and the rest of what PostHog adds is dropped.
@MainActor
final class Usage: ObservableObject {
    @Published var isShared: Bool {
        didSet {
            UserDefaults.standard.set(isShared, forKey: "sharesUsage")
            if isShared { start() } else { stop() }
        }
    }
    /// Only released copies count, so building or testing Readingale doesn't.
    let isAvailable: Bool
    private let key: String, host: String
    private var isRunning = false

    nonisolated private static let allowed: Set<String> = [
        "$app_version", "$os_version", "$lib", "$lib_version", "$process_person_profile", "$geoip_disable", "$ip",
        "previous_version",
    ]

    init() {
        func setting(_ name: String) -> String { Bundle.main.object(forInfoDictionaryKey: name) as? String ?? "" }
        key = setting("PostHogKey")
        host = setting("PostHogHost")
        isAvailable = !key.isEmpty && !setting("SUPublicEDKey").isEmpty
        isShared = UserDefaults.standard.object(forKey: "sharesUsage") as? Bool ?? true
        if isShared { start() }
    }

    func appOpened() {
        let defaults = UserDefaults.standard, now = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        // Copies from before versions were noted have finished the welcome window, and new ones haven't.
        let before = defaults.string(forKey: "lastVersion") ?? (defaults.bool(forKey: "setUp") ? "1.8.1 or earlier" : nil)
        if isAvailable { defaults.set(now, forKey: "lastVersion") }
        if let before, before != now { send("app_updated", ["previous_version": before]) }
        send("app_opened")
    }
    func startedReading() { send("started_reading") }

    /// PostHog adds the time and the random number.
    private func send(_ event: String, _ properties: [String: Any] = [:]) {
        if isRunning { PostHogSDK.shared.capture(event, properties: properties) }
    }

    private func start() {
        guard isAvailable, !isRunning else { return }
        let config = PostHogConfig(projectToken: key, host: host)
        config.getAnonymousId = { _ in UUID() }   // PostHog's own number contains the time it was made
        config.personProfiles = .never
        config.disableGeoIp = true
        config.captureApplicationLifecycleEvents = false
        config.captureScreenViews = false
        config.enableSwizzling = false
        config.preloadFeatureFlags = false
        config.sendFeatureFlagEvent = false
        config.setDefaultPersonProperties = false
        config.flushAt = 1
        config.setBeforeSend { event in
            guard ["app_opened", "app_updated", "started_reading"].contains(event.event) else { return nil }
            event.properties = event.properties.filter { Self.allowed.contains($0.key) }
            event.properties["$ip"] = "0.0.0.0"   // otherwise PostHog notes the address the request came from
            return event
        }
        PostHogSDK.shared.setup(config)
        PostHogSDK.shared.optIn()
        isRunning = true
    }

    private func stop() {
        guard isRunning else { return }
        PostHogSDK.shared.optOut()
        PostHogSDK.shared.reset()   // a new number if it is ever turned on again
        PostHogSDK.shared.close()
        isRunning = false
    }
}
