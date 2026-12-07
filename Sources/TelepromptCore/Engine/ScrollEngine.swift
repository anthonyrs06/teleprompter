import Foundation

public struct ScrollEngine: Equatable, Sendable {
    public private(set) var offset: Double
    public private(set) var maxOffset: Double
    public private(set) var isPlaying: Bool

    /// Cap frame delta so waking from sleep or a system hitch never skips lines.
    private static let maxFrameDeltaSeconds: Double = 0.25

    public init(offset: Double = 0, maxOffset: Double = 0, isPlaying: Bool = false) {
        let safeMax = max(0, maxOffset)
        self.maxOffset = safeMax
        self.offset = min(max(0, offset), safeMax)
        self.isPlaying = isPlaying
    }

    /// Converts reading speed (WPM) and text layout geometry into vertical points per second.
    public static func pointsPerSecond(
        wordsPerMinute: Double,
        fontSize: Double,
        lineSpacing: Double,
        viewportWidth: Double,
        horizontalPadding: Double
    ) -> Double {
        guard wordsPerMinute > 0, fontSize > 0 else { return 0 }
        let usableWidth = max(120, viewportWidth - (horizontalPadding * 2))
        let averageCharWidth = fontSize * 0.52
        let charsPerLine = max(12, usableWidth / averageCharWidth)
        let wordsPerLine = max(2.0, charsPerLine / 5.8)
        let linesPerSecond = (wordsPerMinute / 60.0) / wordsPerLine
        let lineHeight = (fontSize * 1.32) + max(0, lineSpacing)
        return linesPerSecond * lineHeight
    }

    public var progress: Double {
        guard maxOffset > 0 else { return 0 }
        return min(1, max(0, offset / maxOffset))
    }

    public mutating func play() {
        if maxOffset > 0 && offset >= maxOffset {
            offset = 0
        }
        isPlaying = true
    }

    public mutating func pause() {
        isPlaying = false
    }

    public mutating func togglePlayback() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    public mutating func reset() {
        offset = 0
        isPlaying = false
    }

    public mutating func setMaxOffset(_ newMax: Double) {
        maxOffset = max(0, newMax)
        offset = min(max(0, offset), maxOffset)
        if maxOffset == 0 {
            isPlaying = false
        }
    }

    public mutating func seek(to newOffset: Double) {
        offset = min(max(0, newOffset), maxOffset)
    }

    public mutating func nudge(by deltaPoints: Double) {
        seek(to: offset + deltaPoints)
    }

    public mutating func step(deltaTime: Double, pointsPerSecond: Double) {
        guard isPlaying, deltaTime > 0, pointsPerSecond > 0, maxOffset > 0 else { return }
        let safeDelta = min(deltaTime, Self.maxFrameDeltaSeconds)
        let nextOffset = offset + (safeDelta * pointsPerSecond)
        if nextOffset >= maxOffset {
            offset = maxOffset
            isPlaying = false
        } else {
            offset = max(0, nextOffset)
        }
    }
}
