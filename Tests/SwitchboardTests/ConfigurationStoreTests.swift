import XCTest
@testable import Switchboard

final class ConfigurationStoreTests: XCTestCase {
    func testRoundTrip() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let configuration = AppConfiguration(
            projects: [ProjectDefinition(name: "Example", path: "/tmp/example")],
            assistants: [AssistantDefinition(name: "Codex", command: "codex")],
            appearance: .dark
        )

        try store.save(configuration)

        XCTAssertEqual(try store.load(), configuration)
    }

    func testMissingFileLoadsEmptyConfiguration() throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("config.json")

        XCTAssertEqual(try ConfigurationStore(fileURL: file).load(), AppConfiguration())
    }
}
