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

enum OrbitaReleaseDiscovery: Equatable {
    case none, current, available(String), failed

    static func version(_ raw: String) -> [Int]? {
        let v = raw.hasPrefix("v") ? String(raw.dropFirst()) : raw
        let parts = v.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy { (48...57).contains($0) } }),
              parts.allSatisfy({ Int($0) != nil }) else { return nil }
        return parts.compactMap { Int($0) }
    }

    static func interpret(_ data: Data?, status: Int?, official: Bool, installed: String) -> Self {
        guard official else { return .failed }
        if status == 404 { return .none }
        struct Release: Decodable { let tag_name: String; let draft: Bool; let prerelease: Bool }
        guard status == 200, let data, data.count < 1_000_000,
              let release = try? JSONDecoder().decode(Release.self, from: data),
              !release.draft, !release.prerelease,
              let remote = version(release.tag_name), let local = version(installed) else { return .failed }
        return local.lexicographicallyPrecedes(remote) ? .available(remote.map(String.init).joined(separator:".")) : .current
    }

    var code: String {
        switch self { case .none: return "none"; case .current: return "current"; case .available: return "available"; case .failed: return "failed" }
    }
}

@MainActor
final class OrbitaUpdater {
    private let bundle: Bundle
    private let disabledForTests: Bool
    var didChange: (() -> Void)?
    var showDiscoveredRelease: ((String) -> Bool)?
    private var discoveryBusy = false
    private var discoveryResult: OrbitaReleaseDiscovery?
    private var discoveryTimer: Timer?
    private let discoveryKey = "OrbitaReleaseDiscoveryAutomatic"
    private let lastDiscoveryKey = "OrbitaReleaseDiscoveryLastAttempt"
    var automaticDiscovery: Bool { UserDefaults.standard.bool(forKey: discoveryKey) }
    var canDiscover: Bool { !disabledForTests && !isConfigured && !discoveryBusy }

    func scheduleDiscovery() {
        guard !disabledForTests, !isConfigured, automaticDiscovery else { return }
        if discoveryTimer == nil {
            discoveryTimer = Timer.scheduledTimer(withTimeInterval:3600,repeats:true) { [weak self] _ in
                Task { @MainActor in self?.discoverIfDue() }
            }
        }
        discoverIfDue()
    }

    private func discoverIfDue() {
        let last = UserDefaults.standard.object(forKey:lastDiscoveryKey) as? Date ?? .distantPast
        guard automaticDiscovery, Date().timeIntervalSince(last) >= 86400 else { return }
        checkRelease()
    }

    func checkRelease(completion: ((OrbitaReleaseDiscovery) -> Void)? = nil) {
        guard canDiscover else { return }
        discoveryBusy = true
        UserDefaults.standard.set(Date(),forKey:lastDiscoveryKey)
        didChange?()
        let endpoint = URL(string:"https://api.github.com/repos/golfettina/Orbita/releases/latest")!
        let installed = OrbitaUpdateConfiguration.installedVersion(in:bundle.infoDictionary ?? [:])
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        let session = URLSession(configuration:configuration)
        var request = URLRequest(url:endpoint)
        request.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
        request.setValue("Orbita",forHTTPHeaderField:"User-Agent")
        session.dataTask(with:request) { [weak self] data,response,error in
            let http = response as? HTTPURLResponse
            let result = OrbitaReleaseDiscovery.interpret(data,status:http?.statusCode,
                official:error == nil && http?.url == endpoint,installed:installed)
            Task { @MainActor in
                guard let self else { return }
                self.discoveryBusy = false
                self.discoveryResult = result
                self.didChange?()
                if let completion { completion(result) }
                else if self.automaticDiscovery, case .available(let version) = result,
                        UserDefaults.standard.string(forKey:"OrbitaReleaseDiscoveryNotified") != version,
                        self.showDiscoveredRelease?(version) == true {
                    UserDefaults.standard.set(version,forKey:"OrbitaReleaseDiscoveryNotified")
                }
            }
        }.resume()
        session.finishTasksAndInvalidate()
    }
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
        if !isConfigured {
            result["discovery"] = !disabledForTests
            result["canCheck"] = canDiscover
            result["autoCheck"] = !disabledForTests && automaticDiscovery
            result["discoveryStatus"] = discoveryBusy ? "checking" : (discoveryResult?.code ?? "idle")
            if case .available(let version) = discoveryResult { result["latestVersion"] = version }
        }
        return result
    }

    func setAutoCheck(_ enabled: Bool) {
        guard !disabledForTests else { return }
        if !isConfigured {
            UserDefaults.standard.set(enabled,forKey:discoveryKey)
            if enabled { scheduleDiscovery() }
            else { discoveryTimer?.invalidate(); discoveryTimer = nil }
            didChange?()
            return
        }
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
