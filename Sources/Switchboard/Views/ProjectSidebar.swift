import AppKit
import SwiftUI

struct ProjectSidebar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 28)

            HStack {
                Text("Projects")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(height: 34)

            Divider()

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
                        description: Text("Add a project directory to begin.")
                    )
                }
            }

            Divider()

            HStack(spacing: 8) {
                Button(action: chooseProject) {
                    Image(systemName: "plus")
                }
                .help("Add Project")

                Button {
                    if let project = model.selectedProject {
                        model.removeProject(project)
                    }
                } label: {
                    Image(systemName: "minus")
                }
                .disabled(model.selectedProject == nil)
                .help("Remove Selected Project")

                Spacer()

                Button(action: model.refreshAllGitStatuses) {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(model.configuration.projects.isEmpty)
                .help("Refresh Git Status")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 12)
            .frame(height: 34)
        }
        .background(.bar)
    }

    private var selection: Binding<UUID?> {
        Binding(
            get: { model.selectedProjectID },
            set: { model.selectProject($0) }
        )
    }

    private func chooseProject() {
        let panel = NSOpenPanel()
        panel.title = "Add Project"
        panel.prompt = "Add"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            model.addProject(url: url)
        }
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
        case .failed(let message):
            Label("Git unavailable", systemImage: "exclamationmark.triangle")
                .help(message)
        case nil:
            Text("Not refreshed")
        }
    }
}
