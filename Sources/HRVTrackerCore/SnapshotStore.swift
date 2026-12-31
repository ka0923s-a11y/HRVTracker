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
        storageURL(for: HRVConstants.snapshotFilename)
    }

    private var displaySnapshotURL: URL? {
        storageURL(for: HRVConstants.displaySnapshotFilename)
    }

    private func storageURL(for filename: String) -> URL? {
        if let storageDirectory {
            return storageDirectory.appendingPathComponent(filename, isDirectory: false)
        }
        #if canImport(Darwin)
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName)?
            .appendingPathComponent(filename, isDirectory: false)
        #else
        return nil
        #endif
    }

    public func save(_ snapshot: HRVSnapshot) {
        guard let data = try? JSONEncoder.hrvEncoder.encode(snapshot) else { return }
        var displaySnapshot = snapshot
        displaySnapshot.samples = nil
        let displayData = try? JSONEncoder.hrvEncoder.encode(displaySnapshot)
        defaults.set(snapshot.generatedAt.timeIntervalSince1970, forKey: generatedAtDefaultsKey)
        if let snapshotURL {
            do {
                #if canImport(Darwin)
                var directoryResourceValues = URLResourceValues()
                directoryResourceValues.isExcludedFromBackup = true
                var snapshotDirectory = snapshotURL.deletingLastPathComponent()
                try? snapshotDirectory.setResourceValues(directoryResourceValues)
                #endif
                try writeProtected(data, to: snapshotURL)
                if let displaySnapshotURL {
                    if let displayData {
                        do {
                            try writeProtected(displayData, to: displaySnapshotURL)
                        } catch {
                            try? FileManager.default.removeItem(at: displaySnapshotURL)
                        }
                    } else {
                        try? FileManager.default.removeItem(at: displaySnapshotURL)
                    }
                }
                defaults.removeObject(forKey: legacyDefaultsKey)
            } catch {
                defaults.set(data, forKey: legacyDefaultsKey)
            }
        } else {
            defaults.set(data, forKey: legacyDefaultsKey)
        }
    }

    private func writeProtected(_ data: Data, to url: URL) throws {
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        #if canImport(Darwin)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(resourceValues)
        #endif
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

    /// Loads the lightweight snapshot for widgets and Watch displays, excluding measurement-level samples.
    public func loadDisplaySnapshot() -> HRVSnapshot? {
        if let displaySnapshotURL {
            let fullSnapshotExists = snapshotURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
            guard fullSnapshotExists else {
                try? FileManager.default.removeItem(at: displaySnapshotURL)
                return load()
            }
        }
        if let displaySnapshotURL,
           let data = try? Data(contentsOf: displaySnapshotURL) {
            if let snapshot = try? JSONDecoder.hrvDecoder.decode(HRVSnapshot.self, from: data) {
                let savedTimestamp = defaults.object(forKey: generatedAtDefaultsKey) as? TimeInterval
                if savedTimestamp.map({ $0 - snapshot.generatedAt.timeIntervalSince1970 > 1 }) != true {
                    return snapshot
                }
            }
            try? FileManager.default.removeItem(at: displaySnapshotURL)
        }
        return load()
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
        if let displaySnapshotURL {
            try? FileManager.default.removeItem(at: displaySnapshotURL)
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
