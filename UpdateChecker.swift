import Foundation
#if canImport(Sparkle)
import Sparkle
#endif

// The immutable app bundle is the trust root. Never read a replacement feed
// or a signing key from preferences, the web view, or other user input.
enum OrbitaUpdateConfiguration {
    static func trustedFeed(in info: [String: Any]) -> URL? {
        guard let address = info["SUFeedURL"] as? String,
              let parts = URLComponents(string: address),
              parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.fragment == nil,
              let feed = parts.url,
              let key = info["SUPublicEDKey"] as? String,
              let decoded = Data(base64Encoded: key),
              decoded.count == 32, decoded.contains(where: { $0 != 0 }),
              decoded.base64EncodedString() == key else { return nil }
        return feed
    }

    static func installedVersion(in info: [String: Any]) -> String {
        for key in ["CFBundleShortVersionString", "CFBundleVersion"] {
            if let version = info[key] as? String, !version.isEmpty { return version }
        }
        return "—"
    }
}

@MainActor
final class OrbitaUpdater {
    private let bundle: Bundle
    private let disabledForTests: Bool
    var didChange: (() -> Void)?
    #if canImport(Sparkle)
    private var controller: SPUStandardUpdaterController?
    private var observers: [NSKeyValueObservation] = []
    #endif

    init(bundle: Bundle = .main, disabledForTests: Bool = false) {
        self.bundle = bundle
        self.disabledForTests = disabledForTests
    }

    func start() {
        #if canImport(Sparkle)
        guard !disabledForTests, controller == nil,
              OrbitaUpdateConfiguration.trustedFeed(in: bundle.infoDictionary ?? [:]) != nil else { return }
        // Sparkle owns cadence, authentication, user prompts and installation.
        // Our UI never downloads an update or executes an installer.
        let standard = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        controller = standard
        let updater = standard.updater
        observers = [
            updater.observe(\.canCheckForUpdates, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.didChange?() }
            },
            updater.observe(\.automaticallyChecksForUpdates, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.didChange?() }
            },
            updater.observe(\.automaticallyDownloadsUpdates, options: [.new]) { [weak self] _, _ in
                Task { @MainActor in self?.didChange?() }
            }
        ]
        #endif
    }

    var isConfigured: Bool {
        #if canImport(Sparkle)
        return controller != nil
        #else
        return false
        #endif
    }

    var canCheck: Bool {
        #if canImport(Sparkle)
        return controller?.updater.canCheckForUpdates == true
        #else
        return false
        #endif
    }

    func state() -> [String: Any] {
        var result: [String: Any] = [
            "version": OrbitaUpdateConfiguration.installedVersion(in: bundle.infoDictionary ?? [:]),
            "configured": isConfigured, "canCheck": canCheck,
            "autoCheck": false, "autoInstall": false, "canAutoInstall": false
        ]
        #if canImport(Sparkle)
        if let updater = controller?.updater {
            result["autoCheck"] = updater.automaticallyChecksForUpdates
            result["autoInstall"] = updater.automaticallyChecksForUpdates && updater.automaticallyDownloadsUpdates
            result["canAutoInstall"] = updater.automaticallyChecksForUpdates && updater.allowsAutomaticUpdates
        }
        #endif
        return result
    }

    func setAutoCheck(_ enabled: Bool) {
        #if canImport(Sparkle)
        guard let updater = controller?.updater else { return }
        if !enabled && updater.automaticallyDownloadsUpdates {
            updater.automaticallyDownloadsUpdates = false
        }
        updater.automaticallyChecksForUpdates = enabled
        #endif
    }

    func setAutoInstall(_ enabled: Bool) {
        #if canImport(Sparkle)
        guard let updater = controller?.updater, updater.automaticallyChecksForUpdates,
              updater.allowsAutomaticUpdates else { return }
        // Sparkle persists the user's explicit preference. No duplicated defaults.
        updater.automaticallyDownloadsUpdates = enabled
        #endif
    }

    func check(_ sender: Any?) {
        #if canImport(Sparkle)
        guard canCheck else { return }
        controller?.checkForUpdates(sender)
        #endif
    }
}
