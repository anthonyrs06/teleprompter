import XCTest
@testable import TelepromptCore

final class ScriptCueFormatterTests: XCTestCase {
    func testParsesEmptyInputToEmptyBlocks() {
        XCTAssertEqual(ScriptCueFormatter.parse(""), [])
        XCTAssertEqual(ScriptCueFormatter.parse("   "), [])
    }

    func testParsesCuesEmphasisAndDividers() {
        let input = """
        Welcome everyone! [SMILE] Today we are launching **Project Nova**.

        ---
        [PAUSE] Let's look at the demo.
        """

        let blocks = ScriptCueFormatter.parse(input)
        XCTAssertEqual(blocks, [
            .paragraph([
                .text("Welcome everyone! "),
                .cue("SMILE"),
                .text(" Today we are launching "),
                .emphasis("Project Nova"),
                .text(".")
            ]),
            .spacer,
            .divider,
            .paragraph([
                .cue("PAUSE"),
                .text(" Let's look at the demo.")
            ])
        ])
    }

    func testUnclosedBracketsAndAsterisksStayPlainText() {
        let input = "Check [unclosed and **unfinished emphasis"
        let blocks = ScriptCueFormatter.parse(input)
        XCTAssertEqual(blocks, [
            .paragraph([.text("Check [unclosed and **unfinished emphasis")])
        ])
    }

    func testScriptDocumentWordCountExcludesCuesAndDividers() {
        let doc = ScriptDocument(
            title: "Intro",
            body: "[PAUSE] Hello **world** from Zoom\n---\nLet us begin."
        )
        XCTAssertEqual(doc.wordCount, 7)
        XCTAssertEqual(doc.estimatedDurationSeconds(wordsPerMinute: 140), 3.0, accuracy: 0.01)
        XCTAssertEqual(doc.formattedDuration(wordsPerMinute: 140), "0:03")
    }
}
