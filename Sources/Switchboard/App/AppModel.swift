import Foundation

@MainActor
final class AppModel: ObservableObject {
    static let fishTerminalID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!

    @Published private(set) var configuration: AppConfiguration
    @Published var selectedProjectID: UUID?
    @Published private(set) var activeSessionKey: SessionKey?
    @Published private(set) var sessions: [SessionKey: TerminalSession] = [:]
    @Published private(set) var duplicateTabs: [UUID: [DuplicateTerminalTab]] = [:]
    @Published private(set) var gitStatuses: [UUID: GitStatusState] = [:]
    @Published var errorMessage: String?

    private let configurationStore: ConfigurationStore
    private let gitStatusService: GitStatusService
    private var didStart = false

    init(
        configurationStore: ConfigurationStore = ConfigurationStore(),
        gitStatusService: GitStatusService = GitStatusService()
    ) {
        self.configurationStore = configurationStore
        self.gitStatusService = gitStatusService
        do {
            configuration = try configurationStore.load()
            selectedProjectID = configuration.projects.first?.id
        } catch {
            configuration = AppConfiguration()
            errorMessage = "Could not load configuration: \(error.localizedDescription)"
        }
    }

    var selectedProject: ProjectDefinition? {
        configuration.projects.first { $0.id == selectedProjectID }
    }

    var orderedSessions: [TerminalSession] {
        sessions.values.sorted {
            if $0.projectName == $1.projectName {
                return $0.terminalTitle < $1.terminalTitle
            }
            return $0.projectName < $1.projectName
        }
    }

    var selectedProjectDuplicateTabs: [DuplicateTerminalTab] {
        guard let selectedProjectID else { return [] }
        return duplicateTabs[selectedProjectID] ?? []
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        refreshAllGitStatuses()
        activateFish()
    }

    func selectProject(_ projectID: UUID?) {
        selectedProjectID = projectID
        guard let projectID else {
            activeSessionKey = nil
            return
        }
        if let terminalID = activeSessionKey?.terminalID {
            let candidate = SessionKey(projectID: projectID, terminalID: terminalID)
            if sessions[candidate] != nil {
                activeSessionKey = candidate
                sessions[candidate]?.focus()
                return
            }
        }
        if let project = selectedProject {
            activateFish(in: project)
        } else {
            activeSessionKey = nil
        }
    }

    @discardableResult
    func addProject(url: URL) -> Bool {
        let normalizedURL = url.standardizedFileURL.resolvingSymlinksInPath()
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: normalizedURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            errorMessage = "Only folders can be added to Switchboard."
            return false
        }
        guard !configuration.projects.contains(where: { $0.path == normalizedURL.path }) else {
            errorMessage = "That project is already in Switchboard."
            return false
        }
        var next = configuration
        let project = ProjectDefinition(name: normalizedURL.lastPathComponent, path: normalizedURL.path)
        next.projects.append(project)
        guard persist(next) else { return false }
        selectedProjectID = project.id
        refreshGitStatus(for: project)
        activateFish(in: project)
        return true
    }

    func removeProject(_ project: ProjectDefinition) {
        var next = configuration
        next.projects.removeAll { $0.id == project.id }
        guard persist(next) else { return }
        removeSessions { key, _ in key.projectID == project.id }
        duplicateTabs[project.id] = nil
        gitStatuses[project.id] = nil
        if selectedProjectID == project.id {
            selectProject(configuration.projects.first?.id)
        }
    }

    func addAssistant(name: String, command: String) -> Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCommand = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedCommand.isEmpty else {
            errorMessage = "Assistant name and command are required."
            return false
        }
        var next = configuration
        next.assistants.append(AssistantDefinition(name: trimmedName, command: trimmedCommand))
        return persist(next)
    }

    func removeAssistant(_ assistant: AssistantDefinition) {
        var next = configuration
        next.assistants.removeAll { $0.id == assistant.id }
        guard persist(next) else { return }
        removeSessions { _, session in session.sourceTerminalID == assistant.id }
        for projectID in duplicateTabs.keys {
            duplicateTabs[projectID]?.removeAll { $0.sourceTerminalID == assistant.id }
        }
        if activeSessionKey == nil {
            activateFish()
        }
    }

    func activate(_ assistant: AssistantDefinition) {
        guard let project = selectedProject else {
            errorMessage = "Choose a project before starting an assistant."
            return
        }
        activateTerminal(
            id: assistant.id,
            title: assistant.name,
            baseTitle: assistant.name,
            command: assistant.command,
            sourceTerminalID: assistant.id,
            in: project
        )
    }

    func activateFish() {
        guard let project = selectedProject else { return }
        activateFish(in: project)
    }

    private func activateFish(in project: ProjectDefinition) {
        activateTerminal(
            id: Self.fishTerminalID,
            title: "Fish",
            baseTitle: "Fish",
            command: nil,
            sourceTerminalID: Self.fishTerminalID,
            in: project
        )
    }

    func activate(_ tab: DuplicateTerminalTab) {
        guard let project = selectedProject else { return }
        activateTerminal(
            id: tab.id,
            title: tab.title,
            baseTitle: tab.baseTitle,
            command: tab.command,
            sourceTerminalID: tab.sourceTerminalID,
            in: project
        )
    }

    func duplicateActiveTerminal() {
        guard
            let project = selectedProject,
            let activeSessionKey,
            let session = sessions[activeSessionKey]
        else { return }

        let existingTitles = Set(
            ["Fish"]
                + configuration.assistants.map(\.name)
                + (duplicateTabs[project.id] ?? []).map(\.title)
        )
        var copyNumber = 2
        var title = "\(session.baseTitle) \(copyNumber)"
        while existingTitles.contains(title) {
            copyNumber += 1
            title = "\(session.baseTitle) \(copyNumber)"
        }

        let tab = DuplicateTerminalTab(
            id: UUID(),
            title: title,
            baseTitle: session.baseTitle,
            command: session.command,
            sourceTerminalID: session.sourceTerminalID
        )
        duplicateTabs[project.id, default: []].append(tab)
        activate(tab)
    }

    func close(_ tab: DuplicateTerminalTab) {
        guard let projectID = selectedProjectID else { return }
        let key = SessionKey(projectID: projectID, terminalID: tab.id)
        sessions[key]?.terminate()
        sessions[key] = nil
        duplicateTabs[projectID]?.removeAll { $0.id == tab.id }
        if activeSessionKey == key {
            activateFish()
        }
    }

    private func activateTerminal(
        id: UUID,
        title: String,
        baseTitle: String,
        command: String?,
        sourceTerminalID: UUID,
        in project: ProjectDefinition
    ) {
        let key = SessionKey(projectID: project.id, terminalID: id)
        if let session = sessions[key], case .exited = session.phase {
            sessions[key] = nil
        }
        if sessions[key] == nil {
            sessions[key] = TerminalSession(
                key: key,
                project: project,
                title: title,
                baseTitle: baseTitle,
                command: command,
                sourceTerminalID: sourceTerminalID
            )
        }
        activeSessionKey = key
        sessions[key]?.focus()
    }

    func refreshAllGitStatuses() {
        for project in configuration.projects {
            refreshGitStatus(for: project)
        }
    }

    func refreshGitStatus(for project: ProjectDefinition) {
        gitStatuses[project.id] = .loading
        Task {
            do {
                let status = try await gitStatusService.readStatus(at: URL(fileURLWithPath: project.path))
                guard configuration.projects.contains(where: { $0.id == project.id }) else { return }
                gitStatuses[project.id] = .loaded(status)
            } catch GitStatusError.notRepository {
                guard configuration.projects.contains(where: { $0.id == project.id }) else { return }
                gitStatuses[project.id] = .notRepository
            } catch {
                guard configuration.projects.contains(where: { $0.id == project.id }) else { return }
                gitStatuses[project.id] = .failed(error.localizedDescription)
            }
        }
    }

    func terminateAllSessions() {
        for session in sessions.values {
            session.terminate()
        }
        sessions.removeAll()
        activeSessionKey = nil
    }

    private func persist(_ next: AppConfiguration) -> Bool {
        do {
            try configurationStore.save(next)
            configuration = next
            return true
        } catch {
            errorMessage = "Could not save configuration: \(error.localizedDescription)"
            return false
        }
    }

    private func removeSessions(where shouldRemove: (SessionKey, TerminalSession) -> Bool) {
        let keys = sessions.compactMap { key, session in
            shouldRemove(key, session) ? key : nil
        }
        for key in keys {
            sessions[key]?.terminate()
            sessions[key] = nil
            if activeSessionKey == key {
                activeSessionKey = nil
            }
        }
    }
}
