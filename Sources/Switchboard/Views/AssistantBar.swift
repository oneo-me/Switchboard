import SwiftUI

struct AssistantBar: View {
    @ObservedObject var model: AppModel
    @Binding var showsAddAssistant: Bool

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 4) {
                tabButton("Fish", systemImage: "terminal", isActive: isFishActive) {
                    model.activateFish()
                }

                ForEach(model.configuration.assistants) { assistant in
                    tabButton(assistant.name, isActive: isActive(assistant)) {
                        model.activate(assistant)
                    }
                    .contextMenu {
                        Button("Remove", role: .destructive) {
                            model.removeAssistant(assistant)
                        }
                    }
                }

                ForEach(model.selectedProjectDuplicateTabs) { tab in
                    tabButton(tab.title, isActive: isActive(tab)) {
                        model.activate(tab)
                    }
                    .contextMenu {
                        Button("Close", role: .destructive) {
                            model.close(tab)
                        }
                    }
                }

                Button {
                    showsAddAssistant = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .help("Add Assistant")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .scrollIndicators(.hidden)
        .frame(height: 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.bar)
    }

    private var isFishActive: Bool {
        guard let projectID = model.selectedProjectID else { return false }
        return model.activeSessionKey == SessionKey(
            projectID: projectID,
            terminalID: AppModel.fishTerminalID
        )
    }

    private func isActive(_ assistant: AssistantDefinition) -> Bool {
        guard let projectID = model.selectedProjectID else { return false }
        return model.activeSessionKey == SessionKey(projectID: projectID, terminalID: assistant.id)
    }

    private func isActive(_ tab: DuplicateTerminalTab) -> Bool {
        guard let projectID = model.selectedProjectID else { return false }
        return model.activeSessionKey == SessionKey(projectID: projectID, terminalID: tab.id)
    }

    private func tabButton(
        _ title: String,
        systemImage: String? = nil,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
                    .lineLimit(1)
            }
            .font(.callout)
            .padding(.horizontal, 9)
            .frame(height: 25)
            .foregroundStyle(isActive ? Color.white : Color.primary)
            .background(
                isActive ? Color.accentColor : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
