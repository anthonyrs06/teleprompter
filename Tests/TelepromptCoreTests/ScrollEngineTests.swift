import XCTest
@testable import TelepromptCore

final class ScrollEngineTests: XCTestCase {
    func testPointsPerSecondScalesWithWPMAndFontSize() {
        let slow = ScrollEngine.pointsPerSecond(
            wordsPerMinute: 100,
            fontSize: 28,
            lineSpacing: 10,
            viewportWidth: 680,
            horizontalPadding: 28
        )
        let fast = ScrollEngine.pointsPerSecond(
            wordsPerMinute: 200,
            fontSize: 28,
            lineSpacing: 10,
            viewportWidth: 680,
            horizontalPadding: 28
        )
        let largerFont = ScrollEngine.pointsPerSecond(
            wordsPerMinute: 100,
            fontSize: 44,
            lineSpacing: 10,
            viewportWidth: 680,
            horizontalPadding: 28
        )

        XCTAssertGreaterThan(slow, 0)
        XCTAssertEqual(fast, slow * 2.0, accuracy: 0.001)
        XCTAssertGreaterThan(largerFont, slow)
    }

    func testPointsPerSecondReturnsZeroForNonPositiveWPM() {
        XCTAssertEqual(
            ScrollEngine.pointsPerSecond(
                wordsPerMinute: 0,
                fontSize: 28,
                lineSpacing: 10,
                viewportWidth: 680,
                horizontalPadding: 28
            ),
            0
        )
        XCTAssertEqual(
            ScrollEngine.pointsPerSecond(
                wordsPerMinute: -50,
                fontSize: 28,
                lineSpacing: 10,
                viewportWidth: 680,
                horizontalPadding: 28
            ),
            0
        )
    }

    func testStepAdvancesOnlyWhenPlayingAndAutoPausesAtEnd() {
        var engine = ScrollEngine(offset: 0, maxOffset: 100, isPlaying: false)
        engine.step(deltaTime: 0.1, pointsPerSecond: 50)
        XCTAssertEqual(engine.offset, 0)

        engine.play()
        engine.step(deltaTime: 0.2, pointsPerSecond: 50)
        XCTAssertEqual(engine.offset, 10, accuracy: 0.001)
        XCTAssertTrue(engine.isPlaying)

        // Large deltaTime is capped to prevent jumps after sleep/lag
        engine.step(deltaTime: 5.0, pointsPerSecond: 50)
        XCTAssertEqual(engine.offset, 10 + 0.25 * 50, accuracy: 0.001)

        // Advance to end
        for _ in 0..<20 {
            engine.step(deltaTime: 0.1, pointsPerSecond: 100)
        }
        XCTAssertEqual(engine.offset, 100, accuracy: 0.001)
        XCTAssertFalse(engine.isPlaying)
        XCTAssertEqual(engine.progress, 1.0, accuracy: 0.001)
    }

    func testPlayAtEndRestartsFromTop() {
        var engine = ScrollEngine(offset: 100, maxOffset: 100, isPlaying: false)
        engine.play()
        XCTAssertEqual(engine.offset, 0)
        XCTAssertTrue(engine.isPlaying)
    }

    func testNudgeSeekAndMaxOffsetClampWithinBounds() {
        var engine = ScrollEngine(offset: 40, maxOffset: 100, isPlaying: true)
        engine.nudge(by: -60)
        XCTAssertEqual(engine.offset, 0)

        engine.nudge(by: 150)
        XCTAssertEqual(engine.offset, 100)

        engine.seek(to: 50)
        XCTAssertEqual(engine.offset, 50)

        engine.setMaxOffset(30)
        XCTAssertEqual(engine.offset, 30)
        XCTAssertEqual(engine.maxOffset, 30)

        engine.reset()
        XCTAssertEqual(engine.offset, 0)
        XCTAssertFalse(engine.isPlaying)
    }

    func testNegativeOrZeroDeltaTimeIsIgnored() {
        var engine = ScrollEngine(offset: 20, maxOffset: 100, isPlaying: true)
        engine.step(deltaTime: 0, pointsPerSecond: 50)
        engine.step(deltaTime: -0.5, pointsPerSecond: 50)
        XCTAssertEqual(engine.offset, 20)
    }
}
