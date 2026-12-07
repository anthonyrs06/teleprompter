import Foundation

public struct ScriptDocument: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        body: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }

    /// Counts spoken words, excluding bracketed stage cues like `[PAUSE]` and section dividers (`---`).
    public var wordCount: Int {
        let blocks = ScriptCueFormatter.parse(body)
        var count = 0
        for block in blocks {
            guard case let .paragraph(segments) = block else { continue }
            for segment in segments {
                switch segment {
                case let .text(str), let .emphasis(str):
                    count += str.split(whereSeparator: { $0.isWhitespace }).count
                case .cue:
                    continue
                }
            }
        }
        return count
    }

    public func estimatedDurationSeconds(wordsPerMinute: Double) -> TimeInterval {
        guard wordCount > 0, wordsPerMinute > 0 else { return 0 }
        return (Double(wordCount) / wordsPerMinute) * 60.0
    }

    public func formattedDuration(wordsPerMinute: Double) -> String {
        let totalSeconds = Int(estimatedDurationSeconds(wordsPerMinute: wordsPerMinute).rounded())
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    public static func welcomeScript() -> ScriptDocument {
        ScriptDocument(
            title: "Welcome — Zoom Teleprompter Guide",
            body: """
            Hi everyone, thanks for joining today! [SMILE]

            This floating teleprompter sits **right under your laptop camera** so you can keep natural eye contact while presenting on Zoom.

            [PAUSE]

            Try pressing **Option + Space** from any app (even while Zoom or your slides are focused) to start and pause scrolling.
            Use **Option + Up / Down** to adjust reading speed on the fly, and **Option + Left / Right** to nudge backward or forward.

            ---

            **Single-screen tips for Zoom:**

            1. **Screen-Share Shield** is ON by default — even if you share your entire laptop screen in Zoom, attendees will NOT see this teleprompter window.
            2. Toggle **Ghost Mode (Option + G)** to make the teleprompter click-through so you can click Zoom controls or advance slides right underneath it.
            3. Use the menu bar icon at the top of your screen anytime to turn off Ghost Mode, snap back under the camera, or open the Script Editor.

            [BREATHE]

            Paste your own script into the editor, adjust the font size and transparency to taste, and have a great presentation!
            """
        )
    }
}
