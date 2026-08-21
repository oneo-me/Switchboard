import SwiftTerm
import SwiftUI

struct TerminalHostView: NSViewRepresentable {
    let session: TerminalSession
    let isActive: Bool

    func makeNSView(context: Context) -> LocalProcessTerminalView {
        if isActive {
            session.focus()
        }
        return session.terminalView
    }

    func updateNSView(_ nsView: LocalProcessTerminalView, context: Context) {
        if isActive {
            session.focus()
        }
    }
}

