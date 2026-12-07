import XCTest
@testable import TelepromptCore

final class ScriptRepositoryTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TelepromptTests-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testFirstLoadSeedsWelcomeScript() throws {
        let repo = ScriptRepository(directoryURL: tempDir)
        let scripts = try repo.loadScripts()

        XCTAssertEqual(scripts.count, 1)
        XCTAssertFalse(scripts[0].title.isEmpty)
        XCTAssertFalse(scripts[0].body.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: repo.storageURL.path))
    }

    func testUpsertAndDeletePersistAcrossInstances() throws {
        let repo1 = ScriptRepository(directoryURL: tempDir)
        _ = try repo1.loadScripts()

        let created = ScriptDocument(title: "Q4 Review", body: "Revenue grew 40 percent.")
        let afterUpsert = try repo1.upsert(created)
        XCTAssertTrue(afterUpsert.contains(where: { $0.id == created.id }))

        var updated = created
        updated.body = "Revenue grew 45 percent."
        _ = try repo1.upsert(updated)

        let repo2 = ScriptRepository(directoryURL: tempDir)
        let reloaded = try repo2.loadScripts()
        let match = reloaded.first(where: { $0.id == created.id })
        XCTAssertEqual(match?.body, "Revenue grew 45 percent.")

        let afterDelete = try repo2.delete(id: created.id)
        XCTAssertFalse(afterDelete.contains(where: { $0.id == created.id }))
    }

    func testRecoversGracefullyFromCorruptJsonFile() throws {
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let repo = ScriptRepository(directoryURL: tempDir)
        try Data("{ invalid json !!!".utf8).write(to: repo.storageURL)

        let recovered = try repo.loadScripts()
        XCTAssertEqual(recovered.count, 1)
        let backupURL = tempDir.appendingPathComponent("scripts.corrupt.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: backupURL.path))
    }
}
