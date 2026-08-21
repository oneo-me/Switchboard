import XCTest
import SwiftTerm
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

    func testUpdatingAppearancePersistsSelection() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        try store.save(AppConfiguration())
        let model = AppModel(configurationStore: store)

        XCTAssertTrue(model.updateAppearance(.dark))
        XCTAssertEqual(model.configuration.appearance, .dark)
        XCTAssertEqual(try store.load().appearance, .dark)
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

    func testEachProjectRestoresItsLastSelectedTab() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let firstProject = ProjectDefinition(name: "First Project", path: root.path)
        let secondProject = ProjectDefinition(name: "Second Project", path: root.path)
        let firstTab = AssistantDefinition(name: "First", command: "sleep 30")
        let secondTab = AssistantDefinition(name: "Second", command: "sleep 30")
        try store.save(AppConfiguration(
            projects: [firstProject, secondProject],
            assistants: [firstTab, secondTab]
        ))
        let model = AppModel(configurationStore: store)
        defer { model.terminateAllSessions() }

        model.start()
        model.activate(.assistant(secondTab))
        model.selectProject(secondProject.id)
        XCTAssertEqual(model.activeSessionKey?.terminalID, firstTab.id)

        model.selectProject(firstProject.id)
        XCTAssertEqual(model.activeSessionKey?.terminalID, secondTab.id)

        model.selectProject(secondProject.id)
        XCTAssertEqual(model.activeSessionKey?.terminalID, firstTab.id)
    }

    func testActivatingTabByPositionUsesCurrentVisibleOrder() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let project = ProjectDefinition(name: "Example", path: root.path)
        let first = AssistantDefinition(name: "First", command: "sleep 30")
        let second = AssistantDefinition(name: "Second", command: "sleep 30")
        try store.save(AppConfiguration(projects: [project], assistants: [first, second]))
        let model = AppModel(configurationStore: store)
        defer { model.terminateAllSessions() }

        model.start()
        model.duplicateActiveTerminal()
        model.activate(.assistant(second))

        let secondVisibleTab = model.selectedProjectTabs[1]
        model.activateTab(at: 2)
        XCTAssertEqual(model.activeSessionKey?.terminalID, secondVisibleTab.id)

        model.activateTab(at: 9)
        XCTAssertEqual(model.activeSessionKey?.terminalID, secondVisibleTab.id)
    }

    func testUpdatingActiveAssistantRestartsTheSameTab() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = ConfigurationStore(fileURL: root.appendingPathComponent("config.json"))
        let first = AssistantDefinition(name: "First", command: "sleep 30")
        let second = AssistantDefinition(name: "Second", command: "sleep 30")
        let project = ProjectDefinition(name: "Example", path: root.path)
        try store.save(AppConfiguration(projects: [project], assistants: [first, second]))
        let model = AppModel(configurationStore: store)
        defer { model.terminateAllSessions() }

        model.start()
        model.activate(.assistant(second))
        var updatedSecond = second
        updatedSecond.command = "sleep 31"

        XCTAssertTrue(model.updateAssistants([first, updatedSecond]))
        XCTAssertEqual(
            model.activeSessionKey,
            SessionKey(projectID: project.id, terminalID: second.id)
        )
        XCTAssertEqual(
            model.activeSessionKey.flatMap { model.sessions[$0]?.command },
            "sleep 31"
        )
    }

    func testTerminalSessionRunsConfiguredCommand() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let marker = root.appendingPathComponent("launched")
        let project = ProjectDefinition(name: "Example", path: root.path)
        let terminalID = UUID()
        let session = TerminalSession(
            key: SessionKey(projectID: project.id, terminalID: terminalID),
            project: project,
            baseTitle: "Test",
            command: "/usr/bin/touch \(marker.path)",
            sourceTerminalID: terminalID
        )
        defer { session.terminate() }

        for _ in 0..<40 where !FileManager.default.fileExists(atPath: marker.path) {
            try await Task.sleep(for: .milliseconds(50))
        }

        let output = String(
            data: session.terminalView.terminal.getBufferAsData(),
            encoding: .utf8
        ) ?? ""
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: marker.path),
            "phase: \(session.phase), output: \(output)"
        )
    }

    func testForceTerminatingSessionKillsBackgroundProcesses() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let pidFile = root.appendingPathComponent("child-pid")
        let project = ProjectDefinition(name: "Example", path: root.path)
        let terminalID = UUID()
        let command = "sleep 30 & echo $! > \(pidFile.path); wait"
        let session = TerminalSession(
            key: SessionKey(projectID: project.id, terminalID: terminalID),
            project: project,
            baseTitle: "Test",
            command: command,
            sourceTerminalID: terminalID
        )

        for _ in 0..<40 where !FileManager.default.fileExists(atPath: pidFile.path) {
            try await Task.sleep(for: .milliseconds(50))
        }
        let childPID = try XCTUnwrap(
            Int32(String(contentsOf: pidFile, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines))
        )

        session.forceTerminate()

        for _ in 0..<20 where Darwin.kill(childPID, 0) == 0 {
            try await Task.sleep(for: .milliseconds(25))
        }
        XCTAssertEqual(Darwin.kill(childPID, 0), -1)
        XCTAssertEqual(errno, ESRCH)
    }

    func testTerminalColorsFollowEffectiveAppearance() throws {
        let view = AdaptiveTerminalView(frame: .zero)
        view.appearance = try XCTUnwrap(NSAppearance(named: .darkAqua))
        view.applySystemColors()
        let darkBackground = view.terminal.backgroundColor
        let darkForeground = view.terminal.foregroundColor

        view.appearance = try XCTUnwrap(NSAppearance(named: .aqua))
        view.applySystemColors()
        let lightBackground = view.terminal.backgroundColor
        let lightForeground = view.terminal.foregroundColor

        XCTAssertLessThan(colorBrightness(darkBackground), colorBrightness(lightBackground))
        XCTAssertGreaterThan(colorBrightness(darkForeground), colorBrightness(lightForeground))
    }

    private func colorBrightness(_ color: SwiftTerm.Color) -> UInt64 {
        UInt64(color.red) + UInt64(color.green) + UInt64(color.blue)
    }
}
