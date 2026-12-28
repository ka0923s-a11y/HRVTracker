import Foundation

public struct SnapshotStore: Sendable {
    private let suiteName: String
    private let key = "HRVSnapshot.v1"

    public init(suiteName: String = HRVConstants.appGroupIdentifier) {
        self.suiteName = suiteName
    }

    private var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    public func save(_ snapshot: HRVSnapshot) {
        guard let data = try? JSONEncoder.hrvEncoder.encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }

    public func load() -> HRVSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data)
    }

    public func clear() {
        defaults.removeObject(forKey: key)
    }
}

public extension JSONEncoder {
    static var hrvEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

public extension JSONDecoder {
    static var hrvDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
