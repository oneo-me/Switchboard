import AppKit
import SwiftUI

struct ProjectSidebar: View {
    @ObservedObject var model: AppModel
    @State private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(model.configuration.projects) { project in
                        Button {
                            model.selectProject(project.id)
                        } label: {
                            ProjectRow(project: project, state: model.gitStatuses[project.id])
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background {
                                    if project.id == model.selectedProjectID {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color(nsColor: .unemphasizedSelectedContentBackgroundColor))
                                    }
                                }
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                        .contextMenu {
                            Button("Open in Finder", systemImage: "folder") {
                                NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
                            }
                            Button("Refresh") { model.refreshGitStatus(for: project) }
                            Divider()
                            Button("Remove", role: .destructive) { model.removeProject(project) }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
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
            .padding(.top, 30)

            Divider()

            HStack {
                Text("Version \(version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                SettingsLink {
                    Image(systemName: "gearshape")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Settings (⌘,)")
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
        }
        .background(SidebarMaterial())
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

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}

private struct SidebarMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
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
                if status.additions > 0 {
                    Text("+\(status.additions)")
                        .foregroundStyle(.green)
                }
                if status.deletions > 0 {
                    Text("−\(status.deletions)")
                        .foregroundStyle(.red)
                }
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
