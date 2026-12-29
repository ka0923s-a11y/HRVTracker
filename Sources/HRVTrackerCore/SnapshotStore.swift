import Foundation

public struct SnapshotStore: Sendable {
    private let suiteName: String
    private let storageDirectory: URL?
    private let legacyDefaultsKey = "HRVSnapshot.v1"
    private let generatedAtDefaultsKey = "HRVSnapshot.generatedAt.v1"

    public init(suiteName: String = HRVConstants.appGroupIdentifier) {
        self.init(suiteName: suiteName, storageDirectory: nil)
    }

    init(suiteName: String, storageDirectory: URL?) {
        self.suiteName = suiteName
        self.storageDirectory = storageDirectory
    }

    private var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? .standard
    }

    private var snapshotURL: URL? {
        if let storageDirectory {
            return storageDirectory.appendingPathComponent(HRVConstants.snapshotFilename, isDirectory: false)
        }
        #if canImport(Darwin)
        return FileManager.default.containerURL(forSecurityApplicationGroup: suiteName)?
            .appendingPathComponent(HRVConstants.snapshotFilename, isDirectory: false)
        #else
        return nil
        #endif
    }

    public func save(_ snapshot: HRVSnapshot) {
        guard let data = try? JSONEncoder.hrvEncoder.encode(snapshot) else { return }
        defaults.set(snapshot.generatedAt.timeIntervalSince1970, forKey: generatedAtDefaultsKey)
        if let snapshotURL {
            do {
                #if canImport(Darwin)
                var directoryResourceValues = URLResourceValues()
                directoryResourceValues.isExcludedFromBackup = true
                try? snapshotURL.deletingLastPathComponent().setResourceValues(directoryResourceValues)
                #endif
                try data.write(to: snapshotURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
                #if canImport(Darwin)
                var resourceValues = URLResourceValues()
                resourceValues.isExcludedFromBackup = true
                try? snapshotURL.setResourceValues(resourceValues)
                #endif
                defaults.removeObject(forKey: legacyDefaultsKey)
            } catch {
                defaults.set(data, forKey: legacyDefaultsKey)
            }
        } else {
            defaults.set(data, forKey: legacyDefaultsKey)
        }
    }

    public func load() -> HRVSnapshot? {
        var fileSnapshot: HRVSnapshot?
        if let snapshotURL,
           let data = try? Data(contentsOf: snapshotURL) {
            fileSnapshot = try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data)
            if fileSnapshot == nil {
                try? FileManager.default.removeItem(at: snapshotURL)
            }
        }

        var defaultsSnapshot: HRVSnapshot?
        if let data = defaults.data(forKey: legacyDefaultsKey) {
            defaultsSnapshot = try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data)
        }

        if let fileSnapshot {
            if let defaultsSnapshot, defaultsSnapshot.generatedAt > fileSnapshot.generatedAt {
                save(defaultsSnapshot)
                return defaultsSnapshot
            }
            if defaultsSnapshot != nil {
                defaults.removeObject(forKey: legacyDefaultsKey)
            }
            return fileSnapshot
        }

        guard let defaultsSnapshot else { return nil }
        save(defaultsSnapshot)
        return defaultsSnapshot
    }

    public func storedGeneratedAt() -> Date? {
        if let timestamp = defaults.object(forKey: generatedAtDefaultsKey) as? TimeInterval {
            return Date(timeIntervalSince1970: timestamp)
        }
        return load()?.generatedAt
    }

    public func clear() {
        if let snapshotURL {
            try? FileManager.default.removeItem(at: snapshotURL)
        }
        defaults.removeObject(forKey: legacyDefaultsKey)
        defaults.removeObject(forKey: generatedAtDefaultsKey)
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
