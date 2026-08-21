import SwiftUI

struct ProjectSidebar: View {
    @ObservedObject var model: AppModel
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 28)

            List(selection: selection) {
                ForEach(model.configuration.projects) { project in
                    ProjectRow(project: project, state: model.gitStatuses[project.id])
                        .tag(project.id)
                        .contextMenu {
                            Button("Refresh") { model.refreshGitStatus(for: project) }
                            Divider()
                            Button("Remove", role: .destructive) { model.removeProject(project) }
                        }
                }
            }
            .overlay {
                if model.configuration.projects.isEmpty {
                    ContentUnavailableView(
                        "No Projects",
                        systemImage: "folder.badge.plus",
                        description: Text("Drag a folder here to begin.")
                    )
                }
            }
        }
        .background(.bar)
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.accentColor, lineWidth: 2)
                    .padding(4)
                    .allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            var addedDirectory = false
            for url in urls {
                if model.addProject(url: url) {
                    addedDirectory = true
                }
            }
            return addedDirectory
        } isTargeted: { isTargeted in
            isDropTargeted = isTargeted
        }
    }

    private var selection: Binding<UUID?> {
        Binding(
            get: { model.selectedProjectID },
            set: { model.selectProject($0) }
        )
    }
}

private struct ProjectRow: View {
    let project: ProjectDefinition
    let state: GitStatusState?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(project.name)
                .lineLimit(1)
            status
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 3)
        .help(project.path)
    }

    @ViewBuilder
    private var status: some View {
        switch state {
        case .loading:
            HStack(spacing: 5) {
                ProgressView().controlSize(.mini)
                Text("Reading git status…")
            }
        case .loaded(let status):
            HStack(spacing: 8) {
                Label(status.branch, systemImage: "arrow.triangle.branch")
                    .lineLimit(1)
                Text("+\(status.additions)")
                    .foregroundStyle(.green)
                Text("−\(status.deletions)")
                    .foregroundStyle(.red)
            }
        case .notRepository:
            Label("No Git repository", systemImage: "folder")
        case .failed(let message):
            Label("Git unavailable", systemImage: "exclamationmark.triangle")
                .help(message)
        case nil:
            Text("Not refreshed")
        }
    }
}
