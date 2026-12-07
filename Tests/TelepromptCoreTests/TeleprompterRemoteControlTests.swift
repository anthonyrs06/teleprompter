import XCTest
@testable import TelepromptCore

@MainActor
final class TeleprompterRemoteControlTests: XCTestCase {
    private func makeState() -> (PrompterStateMachine, URL) {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TelepromptRemoteTests-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: dir)
        }
        let state = PrompterStateMachine(
            repository: ScriptRepository(directoryURL: dir),
            settingsStore: SettingsStore(directoryURL: dir)
        )
        return (state, dir)
    }

    func testLineHeightMatchesFontAndSpacing() {
        let (state, _) = makeState()
        state.settings.fontSize = 30
        state.settings.lineSpacing = 10
        XCTAssertEqual(state.lineHeight, 30 * 1.32 + 10, accuracy: 0.001)
    }

    func testNudgeByOneLineMovesExactlyOneLineHeight() {
        let (state, _) = makeState()
        state.updateScrollMetrics(contentHeight: 2000, viewportHeight: 240, viewportWidth: 680)
        state.nudgeLines(1)
        XCTAssertEqual(state.scrollOffset, state.lineHeight, accuracy: 0.001)
        state.nudgeLines(-1)
        XCTAssertEqual(state.scrollOffset, 0, accuracy: 0.001)
    }

    func testNudgeByLinesDoesNotGoBelowTopOrPastEnd() {
        let (state, _) = makeState()
        state.updateScrollMetrics(contentHeight: 300, viewportHeight: 240, viewportWidth: 680)
        state.nudgeLines(-5)
        XCTAssertEqual(state.scrollOffset, 0, accuracy: 0.001)
        state.nudgeLines(100)
        XCTAssertEqual(state.scrollOffset, 60, accuracy: 0.001)
    }

    func testPageNudgeMovesAboutFourFifthsOfViewport() {
        let (state, _) = makeState()
        state.updateScrollMetrics(contentHeight: 5000, viewportHeight: 300, viewportWidth: 680)
        state.nudgePage(1)
        XCTAssertEqual(state.scrollOffset, 240, accuracy: 0.001)
        state.nudgePage(-1)
        XCTAssertEqual(state.scrollOffset, 0, accuracy: 0.001)
    }

    func testPauseKeepsPositionWhileSlidesAdvance() {
        let (state, _) = makeState()
        state.updateScrollMetrics(contentHeight: 2000, viewportHeight: 240, viewportWidth: 680)
        state.play()
        state.tick(deltaTime: 0.5)
        let positionBeforePause = state.scrollOffset
        state.pause()
        state.tick(deltaTime: 0.5)
        XCTAssertEqual(state.scrollOffset, positionBeforePause, accuracy: 0.001)
        XCTAssertFalse(state.isPlaying)
    }
}
