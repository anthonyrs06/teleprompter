import Foundation

public struct WindowRect: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

public struct PrompterSettings: Codable, Equatable, Sendable {
    public static let wpmRange: ClosedRange<Double> = 40...320
    public static let fontSizeRange: ClosedRange<Double> = 16...64
    public static let backgroundOpacityRange: ClosedRange<Double> = 0.15...0.98
    public static let textOpacityRange: ClosedRange<Double> = 0.40...1.0
    public static let lineSpacingRange: ClosedRange<Double> = 2...28
    public static let horizontalPaddingRange: ClosedRange<Double> = 8...100

    public var wordsPerMinute: Double
    public var fontSize: Double
    public var backgroundOpacity: Double
    public var textOpacity: Double
    public var lineSpacing: Double
    public var horizontalPadding: Double
    public var hideFromScreenShare: Bool
    public var showReadingGuide: Bool
    public var mirrorHorizontally: Bool
    public var hudFrame: WindowRect?

    public init(
        wordsPerMinute: Double = 135,
        fontSize: Double = 28,
        backgroundOpacity: Double = 0.72,
        textOpacity: Double = 0.98,
        lineSpacing: Double = 10,
        horizontalPadding: Double = 28,
        hideFromScreenShare: Bool = true,
        showReadingGuide: Bool = true,
        mirrorHorizontally: Bool = false,
        hudFrame: WindowRect? = nil
    ) {
        self.wordsPerMinute = wordsPerMinute
        self.fontSize = fontSize
        self.backgroundOpacity = backgroundOpacity
        self.textOpacity = textOpacity
        self.lineSpacing = lineSpacing
        self.horizontalPadding = horizontalPadding
        self.hideFromScreenShare = hideFromScreenShare
        self.showReadingGuide = showReadingGuide
        self.mirrorHorizontally = mirrorHorizontally
        self.hudFrame = hudFrame
    }

    public func clamped() -> PrompterSettings {
        PrompterSettings(
            wordsPerMinute: Self.clamp(wordsPerMinute, to: Self.wpmRange),
            fontSize: Self.clamp(fontSize, to: Self.fontSizeRange),
            backgroundOpacity: Self.clamp(backgroundOpacity, to: Self.backgroundOpacityRange),
            textOpacity: Self.clamp(textOpacity, to: Self.textOpacityRange),
            lineSpacing: Self.clamp(lineSpacing, to: Self.lineSpacingRange),
            horizontalPadding: Self.clamp(horizontalPadding, to: Self.horizontalPaddingRange),
            hideFromScreenShare: hideFromScreenShare,
            showReadingGuide: showReadingGuide,
            mirrorHorizontally: mirrorHorizontally,
            hudFrame: hudFrame
        )
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
