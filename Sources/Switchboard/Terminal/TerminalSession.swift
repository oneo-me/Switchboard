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
    let baseTitle: String
    let command: String
    let sourceTerminalID: UUID
    let terminalView: AdaptiveTerminalView
    @Published private(set) var phase: Phase = .running

    init(
        key: SessionKey,
        project: ProjectDefinition,
        baseTitle: String,
        command: String,
        sourceTerminalID: UUID
    ) {
        id = key
        self.baseTitle = baseTitle
        self.command = command
        self.sourceTerminalID = sourceTerminalID
        terminalView = AdaptiveTerminalView(frame: .zero)
        super.init()

        terminalView.processDelegate = self
        terminalView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        terminalView.applySystemColors()
        terminalView.getTerminal().setCursorStyle(AdaptiveTerminalView.defaultCursorStyle)
        terminalView.subviews
            .compactMap { $0 as? NSScroller }
            .forEach { $0.isHidden = true }

        let environment = Self.shellEnvironment()
        let arguments = command.isEmpty
            ? ["-d", "-f", "-i"]
            : ["-d", "-f", "-c", command]
        terminalView.startProcess(
            executable: "/bin/zsh",
            args: arguments,
            environment: environment,
            currentDirectory: project.path
        )
    }

    private static func shellEnvironment() -> [String] {
        var environment = ProcessInfo.processInfo.environment
        environment["TERM"] = "xterm-256color"
        environment["COLORTERM"] = "truecolor"
        environment["LANG"] = "en_US.UTF-8"
        environment["SHELL"] = "/bin/zsh"
        environment["PATH"] = systemSearchPath()
        return environment.map { "\($0.key)=\($0.value)" }
    }

    private static func systemSearchPath() -> String {
        let fileManager = FileManager.default
        var pathFiles = ["/etc/paths"]
        if let names = try? fileManager.contentsOfDirectory(atPath: "/etc/paths.d") {
            pathFiles += names.sorted().map { "/etc/paths.d/\($0)" }
        }

        var entries = pathFiles.flatMap { path in
            (try? String(contentsOfFile: path, encoding: .utf8))?
                .split(whereSeparator: \.isNewline)
                .map(String.init) ?? []
        }
        if let inheritedPath = ProcessInfo.processInfo.environment["PATH"] {
            entries += inheritedPath.split(separator: ":").map(String.init)
        }

        var seen = Set<String>()
        return entries
            .filter { !$0.isEmpty && seen.insert($0).inserted }
            .joined(separator: ":")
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
            Self.signalProcessSession(processID, signal: SIGTERM)
        }
        terminalView.terminate()
    }

    func forceTerminate() {
        terminalView.processDelegate = nil
        let processID = terminalView.process.shellPid
        if processID > 0 {
            Self.signalProcessSession(processID, signal: SIGKILL)
        }
        terminalView.terminate()
    }

    private static func signalProcessSession(_ sessionID: pid_t, signal: Int32) {
        var capacity = max(proc_listallpids(nil, 0), 1)
        var processIDs = [pid_t](repeating: 0, count: Int(capacity))
        capacity = proc_listallpids(
            &processIDs,
            Int32(processIDs.count * MemoryLayout<pid_t>.stride)
        )
        guard capacity > 0 else {
            Darwin.kill(sessionID, signal)
            return
        }

        for processID in processIDs.prefix(Int(capacity))
        where processID > 0 && getsid(processID) == sessionID {
            Darwin.kill(processID, signal)
        }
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
