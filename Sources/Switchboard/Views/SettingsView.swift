import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var assistants: [AssistantDefinition] = []

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            tabList
            Divider()
            actionBar
        }
        .frame(width: 720, height: 500)
        .onAppear {
            assistants = model.configuration.assistants
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "terminal.fill")
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 44, height: 44)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 3) {
                Text("Terminal Tabs")
                    .font(.title2.weight(.semibold))
                Text("Choose the tabs in each project and the command launched by each one.")
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var tabList: some View {
        List {
            Section {
                ForEach($assistants) { $assistant in
                    tabRow($assistant)
                }
            } header: {
                HStack {
                    Text("Tabs")
                    Spacer()
                    Text("\(assistants.count)")
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
            } footer: {
                Text("Commands run in the project folder using zsh and the system executable path. Leave the command empty for a regular shell.")
            }
        }
        .listStyle(.inset)
        .overlay {
            if assistants.isEmpty {
                ContentUnavailableView {
                    Label("No Terminal Tabs", systemImage: "terminal")
                } description: {
                    Text("Add a tab to open a shell or launch a command.")
                } actions: {
                    Button("Add Tab") { addTab() }
                }
            }
        }
    }

    private func tabRow(_ assistant: Binding<AssistantDefinition>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "terminal")
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))

            VStack(alignment: .leading, spacing: 7) {
                TextField("Tab Name", text: assistant.name)
                    .font(.body.weight(.medium))

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    TextField("Startup command (optional)", text: assistant.command)
                        .font(.system(.body, design: .monospaced))
                }
            }

            orderButtons(for: assistant.wrappedValue.id)

            Button(role: .destructive) {
                assistants.removeAll { $0.id == assistant.wrappedValue.id }
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Remove Tab")
        }
        .padding(.vertical, 6)
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button(action: addTab) {
                Label("Add Tab", systemImage: "plus")
            }

            Spacer()

            Button("Revert") {
                assistants = model.configuration.assistants
            }
            .disabled(!hasChanges)

            Button("Save") {
                if model.updateAssistants(assistants) {
                    assistants = model.configuration.assistants
                }
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!canSave)
        }
        .padding(.horizontal, 24)
        .frame(height: 58)
        .background(.bar)
    }

    private func orderButtons(for id: UUID) -> some View {
        ControlGroup {
            Button {
                move(id, offset: -1)
            } label: {
                Image(systemName: "chevron.up")
            }
            .disabled(assistants.first?.id == id)
            .help("Move Up")

            Button {
                move(id, offset: 1)
            } label: {
                Image(systemName: "chevron.down")
            }
            .disabled(assistants.last?.id == id)
            .help("Move Down")
        }
        .controlSize(.small)
    }

    private var hasChanges: Bool {
        assistants != model.configuration.assistants
    }

    private var canSave: Bool {
        hasChanges
            && assistants.allSatisfy {
                !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
    }

    private func addTab() {
        assistants.append(AssistantDefinition(name: "New Tab", command: ""))
    }

    private func move(_ id: UUID, offset: Int) {
        guard let index = assistants.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard assistants.indices.contains(destination) else { return }
        assistants.swapAt(index, destination)
    }
}
