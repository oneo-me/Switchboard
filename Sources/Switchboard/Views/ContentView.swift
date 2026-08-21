import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var model: AppModel
    @State private var showsAddAssistant = false

    var body: some View {
        HStack(spacing: 0) {
            ProjectSidebar(model: model)
                .frame(width: 260)
            Divider()
            VStack(spacing: 0) {
                AssistantBar(model: model, showsAddAssistant: $showsAddAssistant)
                Divider()
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .task { model.start() }
        .sheet(isPresented: $showsAddAssistant) {
            AddAssistantView(model: model)
        }
        .alert("Switchboard", isPresented: errorBinding) {
            Button("OK") { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.selectedProject == nil {
            ContentUnavailableView(
                "No Project Selected",
                systemImage: "folder",
                description: Text("Add or select a project from the sidebar.")
            )
        } else if model.activeSessionKey == nil {
            ContentUnavailableView(
                "Choose a Terminal",
                systemImage: "terminal",
                description: Text("Choose Fish or an assistant tab to open its terminal.")
            )
        } else {
            SessionStack(model: model)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}
