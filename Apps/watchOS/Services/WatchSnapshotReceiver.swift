import Foundation
import WatchConnectivity
import HRVTrackerCore

final class WatchSnapshotReceiver: NSObject, WCSessionDelegate {
    var onSnapshot: (@MainActor (HRVSnapshot) -> Void)?

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func send(snapshot: HRVSnapshot) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
              let data = try? JSONEncoder.hrvEncoder.encode(snapshot) else { return }
        try? WCSession.default.updateApplicationContext(["snapshot": data])
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        if activationState == .activated, let snapshot = SnapshotStore().load() {
            send(snapshot: snapshot)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["snapshot"] as? Data,
              let snapshot = try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                self?.onSnapshot?(snapshot)
            }
        }
    }
}
