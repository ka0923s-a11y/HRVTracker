import Foundation
import WatchConnectivity
import HRVTrackerCore

final class WatchSnapshotReceiver: NSObject, WCSessionDelegate {
    var onSnapshot: ((HRVSnapshot) -> Void)?

    override init() {
        super.init()
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let data = applicationContext["snapshot"] as? Data,
              let snapshot = try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onSnapshot?(snapshot)
        }
    }
}
