import SwiftUI

struct SessionStack: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack {
            ForEach(model.orderedSessions) { session in
                SessionView(
                    session: session,
                    isActive: model.activeSessionKey == session.id
                )
                .opacity(model.activeSessionKey == session.id ? 1 : 0)
                .allowsHitTesting(model.activeSessionKey == session.id)
                .accessibilityHidden(model.activeSessionKey != session.id)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }
}

private struct SessionView: View {
    @ObservedObject var session: TerminalSession
    let isActive: Bool

    var body: some View {
        ZStack {
            TerminalHostView(session: session, isActive: isActive)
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
