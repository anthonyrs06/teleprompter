import Foundation

public final class SettingsStore: Sendable {
    public let directoryURL: URL
    public let fileURL: URL

    public init(directoryURL: URL = ScriptRepository.defaultDirectoryURL()) {
        self.directoryURL = directoryURL
        self.fileURL = directoryURL.appendingPathComponent("settings.json")
    }

    public func load() -> PrompterSettings {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(PrompterSettings.self, from: data) else {
            return PrompterSettings().clamped()
        }
        return decoded.clamped()
    }

    public func save(_ settings: PrompterSettings) throws {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        let clamped = settings.clamped()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(clamped)
        try data.write(to: fileURL, options: .atomic)
    }
}
