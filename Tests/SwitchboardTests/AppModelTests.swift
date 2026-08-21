import XCTest
@testable import Switchboard

@MainActor
final class AppModelTests: XCTestCase {
    func testUpdatingAssistantsPersistsSettingsOrder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let first = AssistantDefinition(name: "First", command: "first")
        let second = AssistantDefinition(name: "Second", command: "second")
        try store.save(AppConfiguration(assistants: [first, second]))
        let model = AppModel(configurationStore: store)

        var renamed = first
        renamed.name = "Renamed"
        renamed.command = ""
        XCTAssertTrue(model.updateAssistants([second, renamed]))
        XCTAssertEqual(model.configuration.assistants, [second, renamed])
        XCTAssertEqual(try store.load().assistants, [second, renamed])
    }

    func testEnteringProjectActivatesFirstTabAndDuplicateAppearsBesideActiveTab() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let project = ProjectDefinition(name: "Example", path: root.path)
        let first = AssistantDefinition(name: "First", command: "sleep 30")
        let second = AssistantDefinition(name: "Second", command: "sleep 30")
        try store.save(AppConfiguration(projects: [project], assistants: [first, second]))
        let model = AppModel(configurationStore: store)
        defer { model.terminateAllSessions() }

        model.selectProject(nil)
        model.selectProject(project.id)
        XCTAssertEqual(
            model.activeSessionKey,
            SessionKey(projectID: project.id, terminalID: first.id)
        )

        model.activate(.assistant(second))
        model.duplicateActiveTerminal()

        let tabs = model.selectedProjectTabs
        XCTAssertEqual(tabs.count, 3)
        XCTAssertEqual(tabs[0].id, first.id)
        XCTAssertEqual(tabs[1].id, second.id)
        guard case .duplicate = tabs[2] else {
            return XCTFail("Expected the duplicate beside the active tab")
        }
        XCTAssertEqual(model.activeSessionKey?.terminalID, tabs[2].id)
    }
}
