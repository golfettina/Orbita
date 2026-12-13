import Foundation
@main struct UpdateNetworkTest {
    static func main() {
        let signal=DispatchSemaphore(value:0)
        MoleUpdates.check { outcome in
            print("Official GitHub API: \(outcome.key), release \(outcome.tag ?? "unknown")")
            signal.signal()
        }
        if signal.wait(timeout:.now()+20) == .timedOut {exit(2)}
    }
}
