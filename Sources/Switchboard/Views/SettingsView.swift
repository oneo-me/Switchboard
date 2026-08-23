import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        TabView {
            ApplicationSettingsView(model: model)
                .tabItem {
                    Label("Application", systemImage: "gearshape")
                }

            CommandSettingsView(model: model)
                .tabItem {
                    Label("Commands", systemImage: "terminal")
                }
        }
        .frame(width: 720, height: 500)
        .preferredColorScheme(model.configuration.appearance.colorScheme)
    }
}

private struct ApplicationSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Switchboard")
                            .font(.title2.weight(.semibold))
                        Text("Version \(version)")
                            .foregroundStyle(.secondary)
                        Text("One window. Every terminal.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
            }

            Section("Appearance") {
                Picker("Theme", selection: appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Label(appearance.title, systemImage: appearance.symbolName).tag(appearance)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel("Theme")

                if model.configuration.appearance == .system {
                    Text("System follows the appearance selected in macOS.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    private var appearance: Binding<AppAppearance> {
        Binding(
            get: { model.configuration.appearance },
            set: { model.updateAppearance($0) }
        )
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }
}

private struct CommandSettingsView: View {
    @ObservedObject var model: AppModel
    @State private var assistants: [AssistantDefinition] = []

    var body: some View {
        VStack(spacing: 0) {
            commandList
            Divider()
            actionBar
        }
        .onAppear {
            assistants = model.configuration.assistants
        }
    }

    private var commandList: some View {
        List {
            Section {
                ForEach($assistants) { $assistant in
                    commandRow($assistant)
                }
            } header: {
                HStack {
                    Text("Commands")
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
                    Label("No Commands", systemImage: "terminal")
                } description: {
                    Text("Add a command to create a terminal tab in every project.")
                } actions: {
                    Button("Add Command") { addCommand() }
                }
            }
        }
    }

    private func commandRow(_ assistant: Binding<AssistantDefinition>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "terminal")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 6) {
                TextField("Name", text: assistant.name)
                    .font(.body.weight(.medium))

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.tertiary)
                    TextField("zsh", text: assistant.command)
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
            .help("Remove Command")
        }
        .padding(.vertical, 8)
    }

    private var actionBar: some View {
        HStack(spacing: 10) {
            Button(action: addCommand) {
                Label("Add Command", systemImage: "plus")
            }

            Spacer()

            if hasChanges {
                Text("Unsaved Changes")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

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

    private func addCommand() {
        assistants.append(AssistantDefinition(name: "New Command", command: ""))
    }

    private func move(_ id: UUID, offset: Int) {
        guard let index = assistants.firstIndex(where: { $0.id == id }) else { return }
        let destination = index + offset
        guard assistants.indices.contains(destination) else { return }
        assistants.swapAt(index, destination)
    }
}
