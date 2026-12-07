import Foundation

public final class ScriptRepository: Sendable {
    public let directoryURL: URL
    public let storageURL: URL

    public init(directoryURL: URL = ScriptRepository.defaultDirectoryURL()) {
        self.directoryURL = directoryURL
        self.storageURL = directoryURL.appendingPathComponent("scripts.json")
    }

    public static func defaultDirectoryURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return appSupport.appendingPathComponent("Teleprompt", isDirectory: true)
    }

    public func loadScripts() throws -> [ScriptDocument] {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: storageURL.path) {
            let seeded = [ScriptDocument.welcomeScript()]
            try saveScripts(seeded)
            return seeded
        }

        let data = try Data(contentsOf: storageURL)
        do {
            let decoder = makeDecoder()
            let decoded = try decoder.decode([ScriptDocument].self, from: data)
            if decoded.isEmpty {
                let seeded = [ScriptDocument.welcomeScript()]
                try saveScripts(seeded)
                return seeded
            }
            return decoded
        } catch {
            let backupURL = directoryURL.appendingPathComponent("scripts.corrupt.json")
            try? fileManager.removeItem(at: backupURL)
            try? fileManager.moveItem(at: storageURL, to: backupURL)

            let seeded = [ScriptDocument.welcomeScript()]
            try saveScripts(seeded)
            return seeded
        }
    }

    public func saveScripts(_ scripts: [ScriptDocument]) throws {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        let encoder = makeEncoder()
        let data = try encoder.encode(scripts)
        try data.write(to: storageURL, options: .atomic)
    }

    @discardableResult
    public func upsert(_ script: ScriptDocument) throws -> [ScriptDocument] {
        var current = try loadScripts()
        if let index = current.firstIndex(where: { $0.id == script.id }) {
            current[index] = script
        } else {
            current.insert(script, at: 0)
        }
        try saveScripts(current)
        return current
    }

    @discardableResult
    public func delete(id: UUID) throws -> [ScriptDocument] {
        var current = try loadScripts()
        current.removeAll { $0.id == id }
        try saveScripts(current)
        return current
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
