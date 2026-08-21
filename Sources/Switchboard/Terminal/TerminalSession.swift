import AppKit
import Combine
import Darwin
import SwiftTerm

@MainActor
final class TerminalSession: NSObject, ObservableObject, Identifiable {
    enum Phase: Equatable {
        case running
        case exited(Int32?)
    }

    let id: SessionKey
    let projectName: String
    let terminalTitle: String
    let baseTitle: String
    let command: String?
    let sourceTerminalID: UUID
    let terminalView: LocalProcessTerminalView
    @Published private(set) var phase: Phase = .running

    init(
        key: SessionKey,
        project: ProjectDefinition,
        title: String,
        baseTitle: String,
        command: String?,
        sourceTerminalID: UUID
    ) {
        id = key
        projectName = project.name
        terminalTitle = title
        self.baseTitle = baseTitle
        self.command = command
        self.sourceTerminalID = sourceTerminalID
        terminalView = LocalProcessTerminalView(frame: .zero)
        super.init()

        terminalView.processDelegate = self
        terminalView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        terminalView.nativeBackgroundColor = .textBackgroundColor
        terminalView.nativeForegroundColor = .textColor
        terminalView.subviews
            .compactMap { $0 as? NSScroller }
            .forEach { $0.isHidden = true }

        var environment = Terminal.getEnvironmentVariables(termName: "xterm-256color")
        environment.removeAll { $0.hasPrefix("LANG=") }
        environment.append("LANG=en_US.UTF-8")
        var arguments = ["--login", "--interactive"]
        if let command {
            arguments += ["--command", command]
        }
        terminalView.startProcess(
            executable: "/opt/homebrew/bin/fish",
            args: arguments,
            environment: environment,
            currentDirectory: project.path
        )
    }

    func focus() {
        DispatchQueue.main.async { [weak terminalView] in
            guard let terminalView, let window = terminalView.window else { return }
            window.makeFirstResponder(terminalView)
        }
    }

    func terminate() {
        terminalView.processDelegate = nil
        let processID = terminalView.process.shellPid
        if processID > 0 {
            Darwin.kill(-processID, SIGTERM)
        }
        terminalView.terminate()
    }
}

extension TerminalSession: LocalProcessTerminalViewDelegate {
    nonisolated func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}
    nonisolated func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}
    nonisolated func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

    nonisolated func processTerminated(source: TerminalView, exitCode: Int32?) {
        Task { @MainActor [weak self] in
            self?.phase = .exited(exitCode)
        }
    }
}
