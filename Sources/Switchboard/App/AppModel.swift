import Foundation

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var configuration: AppConfiguration
    @Published var selectedProjectID: UUID?
    @Published private(set) var activeSessionKey: SessionKey?
    @Published private(set) var sessions: [SessionKey: TerminalSession] = [:]
    @Published private(set) var duplicateTabs: [UUID: [DuplicateTerminalTab]] = [:]
    @Published private(set) var runtimeTabOrders: [UUID: [UUID]] = [:]
    @Published private(set) var gitStatuses: [UUID: GitStatusState] = [:]
    @Published var errorMessage: String?

    private let configurationStore: ConfigurationStore
    private let gitStatusService: GitStatusService
    private var fileSystemObserver: ProjectFileSystemObserver?
    private var gitRefreshVersions: [UUID: Int] = [:]
    private var selectedTerminalIDs: [UUID: UUID] = [:]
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
        fileSystemObserver = ProjectFileSystemObserver { [weak self] changedPaths in
            Task { @MainActor [weak self] in
                self?.refreshGitStatuses(forPaths: changedPaths)
            }
        }
    }

    var selectedProject: ProjectDefinition? {
        configuration.projects.first { $0.id == selectedProjectID }
    }

    var selectedProjectTabs: [TerminalTab] {
        guard let selectedProjectID else { return [] }
        let tabs = configuration.assistants.map(TerminalTab.assistant)
            + (duplicateTabs[selectedProjectID] ?? []).map(TerminalTab.duplicate)
        let tabsByID = Dictionary(uniqueKeysWithValues: tabs.map { ($0.id, $0) })
        let preferredOrder = runtimeTabOrders[selectedProjectID] ?? configuration.assistants.map(\.id)
        let ordered = preferredOrder.compactMap { tabsByID[$0] }
        let orderedIDs = Set(ordered.map(\.id))
        return ordered + tabs.filter { !orderedIDs.contains($0.id) }
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        updateFileSystemObservation()
        refreshAllGitStatuses()
        activateSelectedTab()
    }

    func selectProject(_ projectID: UUID?) {
        guard selectedProjectID != projectID else { return }
        selectedProjectID = projectID
        activeSessionKey = nil
        activateSelectedTab()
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
        updateFileSystemObservation()
        selectedProjectID = project.id
        refreshGitStatus(for: project)
        activeSessionKey = nil
        activateSelectedTab()
        return true
    }

    func removeProject(_ project: ProjectDefinition) {
        var next = configuration
        next.projects.removeAll { $0.id == project.id }
        guard persist(next) else { return }
        updateFileSystemObservation()
        removeSessions { key, _ in key.projectID == project.id }
        duplicateTabs[project.id] = nil
        runtimeTabOrders[project.id] = nil
        selectedTerminalIDs[project.id] = nil
        gitStatuses[project.id] = nil
        gitRefreshVersions[project.id] = nil
        if selectedProjectID == project.id {
            selectProject(configuration.projects.first?.id)
        }
    }

    func updateAssistants(_ assistants: [AssistantDefinition]) -> Bool {
        let activeSourceTerminalID = activeSessionKey.flatMap { sessions[$0]?.sourceTerminalID }
        let assistants = assistants.map {
            AssistantDefinition(
                id: $0.id,
                name: $0.name.trimmingCharacters(in: .whitespacesAndNewlines),
                command: $0.command.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
        guard assistants.allSatisfy({ !$0.name.isEmpty }) else {
            errorMessage = "Every tab needs a name."
            return false
        }

        let nextByID = Dictionary(uniqueKeysWithValues: assistants.map { ($0.id, $0) })
        let changedSourceIDs = Set(configuration.assistants.compactMap { assistant in
            nextByID[assistant.id] == assistant ? nil : assistant.id
        })
        var next = configuration
        next.assistants = assistants
        guard persist(next) else { return false }

        removeSessions { _, session in changedSourceIDs.contains(session.sourceTerminalID) }
        for projectID in Array(duplicateTabs.keys) {
            let removedIDs = Set(
                (duplicateTabs[projectID] ?? [])
                    .filter { changedSourceIDs.contains($0.sourceTerminalID) }
                    .map(\.id)
            )
            duplicateTabs[projectID]?.removeAll { removedIDs.contains($0.id) }
            runtimeTabOrders[projectID]?.removeAll { removedIDs.contains($0) }
        }

        let projectIDs = Set(runtimeTabOrders.keys).union(duplicateTabs.keys)
        for projectID in projectIDs {
            let duplicates = duplicateTabs[projectID] ?? []
            runtimeTabOrders[projectID] = assistants.flatMap { assistant in
                [assistant.id] + duplicates
                    .filter { $0.sourceTerminalID == assistant.id }
                    .map(\.id)
            }
        }
        if activeSessionKey == nil {
            if let activeSourceTerminalID,
               let tab = selectedProjectTabs.first(where: {
                   $0.sourceTerminalID == activeSourceTerminalID && !$0.isDuplicate
               }) {
                activate(tab)
            } else {
                activateSelectedTab()
            }
        }
        return true
    }

    @discardableResult
    func updateAppearance(_ appearance: AppAppearance) -> Bool {
        var next = configuration
        next.appearance = appearance
        return persist(next)
    }

    func activate(_ tab: TerminalTab) {
        guard let project = selectedProject else {
            errorMessage = "Choose a project before starting an assistant."
            return
        }
        activateTerminal(
            id: tab.id,
            baseTitle: tab.baseTitle,
            command: tab.command,
            sourceTerminalID: tab.sourceTerminalID,
            in: project
        )
    }

    func activateTab(at position: Int) {
        let index = position - 1
        guard selectedProjectTabs.indices.contains(index) else { return }
        activate(selectedProjectTabs[index])
    }

    func duplicateActiveTerminal() {
        guard
            let project = selectedProject,
            let activeSessionKey,
            let session = sessions[activeSessionKey]
        else { return }

        let existingTitles = Set(
            configuration.assistants.map(\.name)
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
        var order = selectedProjectTabs.map(\.id)
        duplicateTabs[project.id, default: []].append(tab)
        if let activeIndex = order.firstIndex(of: activeSessionKey.terminalID) {
            order.insert(tab.id, at: activeIndex + 1)
        } else {
            order.append(tab.id)
        }
        runtimeTabOrders[project.id] = order
        activate(.duplicate(tab))
    }

    func close(_ tab: DuplicateTerminalTab) {
        guard let projectID = selectedProjectID else { return }
        let key = SessionKey(projectID: projectID, terminalID: tab.id)
        let order = selectedProjectTabs.map(\.id)
        let removedIndex = order.firstIndex(of: tab.id)
        sessions[key]?.terminate()
        sessions[key] = nil
        duplicateTabs[projectID]?.removeAll { $0.id == tab.id }
        runtimeTabOrders[projectID]?.removeAll { $0 == tab.id }
        if activeSessionKey == key {
            let remainingTabs = selectedProjectTabs
            guard !remainingTabs.isEmpty else {
                activeSessionKey = nil
                return
            }
            let nextIndex = min(removedIndex ?? 0, remainingTabs.count - 1)
            activate(remainingTabs[nextIndex])
        }
    }

    private func activateSelectedTab() {
        guard let projectID = selectedProjectID else { return }
        let tabs = selectedProjectTabs
        let selectedTab = selectedTerminalIDs[projectID]
            .flatMap { selectedID in tabs.first { $0.id == selectedID } }
        guard let tab = selectedTab ?? tabs.first else { return }
        activate(tab)
    }

    private func activateTerminal(
        id: UUID,
        baseTitle: String,
        command: String,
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
                baseTitle: baseTitle,
                command: command,
                sourceTerminalID: sourceTerminalID
            )
        }
        selectedTerminalIDs[project.id] = id
        activeSessionKey = key
        sessions[key]?.focus()
    }

    func refreshAllGitStatuses() {
        for project in configuration.projects {
            refreshGitStatus(for: project)
        }
    }

    func refreshGitStatus(for project: ProjectDefinition, showsLoading: Bool = true) {
        let refreshVersion = gitRefreshVersions[project.id, default: 0] + 1
        gitRefreshVersions[project.id] = refreshVersion
        if showsLoading {
            gitStatuses[project.id] = .loading
        }
        Task {
            do {
                let status = try await gitStatusService.readStatus(at: URL(fileURLWithPath: project.path))
                guard isCurrentGitRefresh(refreshVersion, for: project.id) else { return }
                gitStatuses[project.id] = .loaded(status)
            } catch GitStatusError.notRepository {
                guard isCurrentGitRefresh(refreshVersion, for: project.id) else { return }
                gitStatuses[project.id] = .notRepository
            } catch {
                guard isCurrentGitRefresh(refreshVersion, for: project.id) else { return }
                gitStatuses[project.id] = .failed(error.localizedDescription)
            }
        }
    }

    func terminateAllSessions(forcefully: Bool = false) {
        fileSystemObserver?.stop()
        for session in sessions.values {
            if forcefully {
                session.forceTerminate()
            } else {
                session.terminate()
            }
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

    private func updateFileSystemObservation() {
        fileSystemObserver?.observe(paths: configuration.projects.map(\.path))
    }

    private func refreshGitStatuses(forPaths paths: Set<String>) {
        for project in configuration.projects where paths.contains(project.path) {
            refreshGitStatus(for: project, showsLoading: false)
        }
    }

    private func isCurrentGitRefresh(_ version: Int, for projectID: UUID) -> Bool {
        gitRefreshVersions[projectID] == version
            && configuration.projects.contains(where: { $0.id == projectID })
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
