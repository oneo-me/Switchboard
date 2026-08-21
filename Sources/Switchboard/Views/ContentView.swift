import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            ProjectSidebar(model: model)
                .frame(width: 220)
                .ignoresSafeArea(.container, edges: .top)
            Divider()
                .ignoresSafeArea(.container, edges: .top)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.container, edges: .top)
        }
        .preferredColorScheme(model.configuration.appearance.colorScheme)
        .task { model.start() }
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
        } else {
            TerminalTabsView(model: model)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )
    }
}
