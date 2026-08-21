import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @State private var assistants: [AssistantDefinition] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Terminal Tabs")
                .font(.title2.weight(.semibold))

            Text("Configure which tabs appear in the main window and the command each one runs.")
                .foregroundStyle(.secondary)

            List {
                ForEach($assistants) { $assistant in
                    HStack(spacing: 10) {
                        TextField("Name", text: $assistant.name)
                            .frame(width: 140)
                        TextField("Startup Command (Optional)", text: $assistant.command)
                            .frame(maxWidth: .infinity)
                        orderButtons(for: assistant.id)
                        Button(role: .destructive) {
                            assistants.removeAll { $0.id == assistant.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                        .help("Remove Tab")
                    }
                    .padding(.vertical, 3)
                }
            }
            .overlay {
                if assistants.isEmpty {
                    ContentUnavailableView(
                        "No Terminal Tabs",
                        systemImage: "terminal",
                        description: Text("Add a tab to get started.")
                    )
                }
            }

            HStack {
                Button {
                    assistants.append(AssistantDefinition(name: "New Tab", command: ""))
                } label: {
                    Label("Add Tab", systemImage: "plus")
                }

                Spacer()

                Button("Revert") {
                    assistants = model.configuration.assistants
                }
                .disabled(assistants == model.configuration.assistants)

                Button("Save") {
                    if model.updateAssistants(assistants) {
                        assistants = model.configuration.assistants
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
        }
        .padding(24)
        .frame(width: 680, height: 440)
        .onAppear {
            assistants = model.configuration.assistants
        }
    }

    private func orderButtons(for id: UUID) -> some View {
        HStack(spacing: 2) {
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
        .buttonStyle(.borderless)
    }

    private var canSave: Bool {
        assistants != model.configuration.assistants
            && assistants.allSatisfy {
                !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
    }

    private func move(_ id: UUID, offset: Int) {
        guard let index = assistants.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard assistants.indices.contains(destination) else { return }
        assistants.swapAt(index, destination)
    }
}
