import XCTest
@testable import TelepromptCore

@MainActor
final class PrompterStateMachineTests: XCTestCase {
    private func makeTempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TelepromptStateTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: dir)
        }
        return dir
    }

    func testInitializesWithSeededScriptAndDefaults() {
        let tempDir = makeTempDir()
        let state = PrompterStateMachine(
            repository: ScriptRepository(directoryURL: tempDir),
            settingsStore: SettingsStore(directoryURL: tempDir)
        )

        XCTAssertFalse(state.scripts.isEmpty)
        XCTAssertNotNil(state.selectedScript)
        XCTAssertFalse(state.isPlaying)
        XCTAssertFalse(state.isClickThrough)
        XCTAssertTrue(state.settings.hideFromScreenShare)
    }

    func testPlaybackSpeedGhostAndVisibilityTransitions() {
        let tempDir = makeTempDir()
        let state = PrompterStateMachine(
            repository: ScriptRepository(directoryURL: tempDir),
            settingsStore: SettingsStore(directoryURL: tempDir)
        )

        state.updateScrollMetrics(contentHeight: 1200, viewportHeight: 240, viewportWidth: 680)
        state.togglePlayback()
        XCTAssertTrue(state.isPlaying)

        state.tick(deltaTime: 0.1)
        XCTAssertGreaterThan(state.scrollOffset, 0)

        let beforeWPM = state.settings.wordsPerMinute
        state.adjustSpeed(by: 20)
        XCTAssertEqual(state.settings.wordsPerMinute, beforeWPM + 20)

        state.nudge(by: -1000)
        XCTAssertEqual(state.scrollOffset, 0)

        state.toggleClickThrough()
        XCTAssertTrue(state.isClickThrough)

        state.toggleHUDVisibility()
        XCTAssertTrue(state.isHUDVisible)
        state.toggleHUDVisibility()
        XCTAssertFalse(state.isHUDVisible)
    }

    func testCreatingAndSwitchingScriptsResetsScrollAndPauses() {
        let tempDir = makeTempDir()
        let state = PrompterStateMachine(
            repository: ScriptRepository(directoryURL: tempDir),
            settingsStore: SettingsStore(directoryURL: tempDir)
        )

        state.updateScrollMetrics(contentHeight: 1000, viewportHeight: 200, viewportWidth: 680)
        state.play()
        state.tick(deltaTime: 0.2)
        XCTAssertGreaterThan(state.scrollOffset, 0)

        let second = state.createScript(title: "Pitch", body: "Hello investors.")
        XCTAssertEqual(state.selectedScriptID, second.id)
        XCTAssertEqual(state.scrollOffset, 0)
        XCTAssertFalse(state.isPlaying)

        state.updateSelectedScript(title: "Updated Pitch", body: "Updated body text.")
        XCTAssertEqual(state.selectedScript?.title, "Updated Pitch")
        XCTAssertEqual(state.selectedScript?.body, "Updated body text.")
    }
}
