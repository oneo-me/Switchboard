import XCTest
@testable import Switchboard

final class GitStatusServiceTests: XCTestCase {
    func testParsesTextAndBinaryNumstat() {
        let output = "12\t3\tSources/App.swift\n-\t-\tAssets/Icon.png\n4\t0\tREADME.md\n"

        let totals = GitStatusService.parseNumstat(output)

        XCTAssertEqual(totals.additions, 16)
        XCTAssertEqual(totals.deletions, 3)
    }

    func testReadsTrackedAndUntrackedLineChanges() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try runGit(["init", "-q"], at: root)

        let trackedFile = root.appendingPathComponent("tracked.txt")
        try Data("one\n".utf8).write(to: trackedFile)
        try runGit(["add", "tracked.txt"], at: root)
        try runGit([
            "-c", "user.name=Switchboard Tests",
            "-c", "user.email=switchboard@example.invalid",
            "commit", "-q", "-m", "Initial",
        ], at: root)

        try Data("one\ntwo\n".utf8).write(to: trackedFile)
        try Data("alpha\nbeta".utf8).write(to: root.appendingPathComponent("untracked.txt"))

        let status = try await GitStatusService().readStatus(at: root)

        XCTAssertEqual(status.additions, 3)
        XCTAssertEqual(status.deletions, 0)
        XCTAssertFalse(status.branch.isEmpty)
    }

    func testReportsOrdinaryDirectoryAsNotRepository() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

        do {
            _ = try await GitStatusService().readStatus(at: root)
            XCTFail("Expected a non-repository result")
        } catch GitStatusError.notRepository {
        }
    }

    private func runGit(_ arguments: [String], at directory: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", directory.path] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_CONFIG_GLOBAL"] = "/dev/null"
        environment["GIT_CONFIG_NOSYSTEM"] = "1"
        process.environment = environment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }
}
