import XCTest
@testable import TelepromptCore

final class SettingsStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TelepromptSettingsTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testLoadsDefaultsWhenMissing() {
        let store = SettingsStore(directoryURL: tempDir)
        let settings = store.load()

        XCTAssertEqual(settings.wordsPerMinute, 135)
        XCTAssertTrue(settings.hideFromScreenShare)
        XCTAssertTrue(settings.showReadingGuide)
        XCTAssertFalse(settings.mirrorHorizontally)
    }

    func testClampsOutOfRangeValuesOnSaveAndLoad() throws {
        let store = SettingsStore(directoryURL: tempDir)
        var settings = PrompterSettings()
        settings.wordsPerMinute = 999
        settings.fontSize = 4
        settings.backgroundOpacity = 2.0
        settings.textOpacity = 0.05
        settings.lineSpacing = -10
        settings.horizontalPadding = 500
        settings.hideFromScreenShare = false

        try store.save(settings)
        let loaded = store.load()

        XCTAssertEqual(loaded.wordsPerMinute, PrompterSettings.wpmRange.upperBound)
        XCTAssertEqual(loaded.fontSize, PrompterSettings.fontSizeRange.lowerBound)
        XCTAssertEqual(loaded.backgroundOpacity, PrompterSettings.backgroundOpacityRange.upperBound)
        XCTAssertEqual(loaded.textOpacity, PrompterSettings.textOpacityRange.lowerBound)
        XCTAssertEqual(loaded.lineSpacing, PrompterSettings.lineSpacingRange.lowerBound)
        XCTAssertEqual(loaded.horizontalPadding, PrompterSettings.horizontalPaddingRange.upperBound)
        XCTAssertFalse(loaded.hideFromScreenShare)
    }
}
