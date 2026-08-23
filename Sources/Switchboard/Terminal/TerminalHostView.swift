import SwiftTerm
import SwiftUI

struct TerminalHostView: NSViewRepresentable {
    let session: TerminalSession
    let isActive: Bool
    @Environment(\.colorScheme) private var colorScheme

    final class Coordinator {
        var appliedColorScheme: ColorScheme?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        context.coordinator.appliedColorScheme = colorScheme
        if isActive {
            session.focus()
        }
        return session.terminalView
    }

    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {
        if context.coordinator.appliedColorScheme != colorScheme {
            context.coordinator.appliedColorScheme = colorScheme
            session.terminalView.applySystemColors()
        }
        if isActive {
            session.focus()
        }
    }
}
