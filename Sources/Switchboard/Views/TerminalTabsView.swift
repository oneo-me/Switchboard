import SwiftUI

struct TerminalTabsView: View {
    @ObservedObject var model: AppModel
    @State private var selectedTabID: UUID?

    var body: some View {
        VStack(spacing: 0) {
            if !model.selectedProjectTabs.isEmpty {
                tabBar
                    .frame(height: 44)
                Divider()
            }

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .textBackgroundColor))
        .onAppear {
            selectedTabID = model.activeSessionKey?.terminalID
        }
        .onChange(of: selectedTabID) { _, id in
            guard
                let id,
                id != model.activeSessionKey?.terminalID,
                let tab = model.selectedProjectTabs.first(where: { $0.id == id })
            else {
                return
            }
            model.activate(tab)
        }
        .onChange(of: model.activeSessionKey?.terminalID) { _, id in
            guard selectedTabID != id else { return }
            selectedTabID = id
        }
    }

    private var tabBar: some View {
        Picker("Terminal", selection: $selectedTabID) {
            ForEach(model.selectedProjectTabs) { tab in
                Text(tab.title)
                    .lineLimit(1)
                    .padding(.leading, tab.isDuplicate ? 18 : 0)
                    .tag(Optional(tab.id))
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .controlSize(.large)
        .buttonSizing(.flexible)
        .frame(maxWidth: .infinity)
        .overlay { closeButtons }
        .padding(.horizontal, 8)
    }

    private var closeButtons: some View {
        HStack(spacing: 0) {
            ForEach(model.selectedProjectTabs) { tab in
                HStack {
                    if case .duplicate(let duplicate) = tab {
                        Button {
                            model.close(duplicate)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.semibold))
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Close Duplicate")
                        .padding(.leading, 6)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.selectedProjectTabs.isEmpty {
            ContentUnavailableView(
                "No Terminal Tabs",
                systemImage: "terminal",
                description: Text("Add terminal tabs in Settings.")
            )
        } else if
            let key = model.activeSessionKey,
            let session = model.sessions[key]
        {
            SessionView(session: session)
                .id(key)
        } else {
            Color(nsColor: .textBackgroundColor)
        }
    }
}

private struct SessionView: View {
    @ObservedObject var session: TerminalSession

    var body: some View {
        ZStack {
            TerminalHostView(session: session, isActive: true)
                .padding(8)

            if case .exited(let code) = session.phase {
                VStack(spacing: 10) {
                    Image(systemName: "terminal")
                        .font(.largeTitle)
                    Text("Assistant exited")
                        .font(.headline)
                    Text(exitDescription(code))
                        .foregroundStyle(.secondary)
                }
                .padding(24)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func exitDescription(_ code: Int32?) -> String {
        if let code {
            return "Process finished with exit code \(code)."
        }
        return "The terminal process ended."
    }
}
