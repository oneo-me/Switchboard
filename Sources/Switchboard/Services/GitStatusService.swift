import Foundation

struct GitStatusService: Sendable {
    func readStatus(at directory: URL) async throws -> GitStatus {
        try await Task.detached(priority: .utility) {
            let repositoryCheck = try Self.runGit(
                ["rev-parse", "--is-inside-work-tree"],
                at: directory,
                acceptedExitCodes: [0, 128]
            )
            guard repositoryCheck.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
                throw GitStatusError.notRepository
            }

            let branchResult = try Self.runGit(
                ["symbolic-ref", "--quiet", "--short", "HEAD"],
                at: directory,
                acceptedExitCodes: [0, 1]
            )
            let branch = branchResult.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedBranch = branch.isEmpty ? "Detached HEAD" : branch

            let diff = try Self.runGit(
                ["diff", "--numstat", "HEAD", "--", "."],
                at: directory,
                acceptedExitCodes: [0, 128]
            )
            var totals = Self.parseNumstat(diff)

            let untracked = try Self.runGit(
                ["ls-files", "--others", "--exclude-standard", "-z"],
                at: directory
            )
            for path in untracked.split(separator: "\0") {
                let fileURL = directory.appendingPathComponent(String(path))
                totals.additions += Self.lineCount(at: fileURL)
            }

            return GitStatus(
                branch: resolvedBranch,
                additions: totals.additions,
                deletions: totals.deletions
            )
        }.value
    }

    static func parseNumstat(_ output: String) -> (additions: Int, deletions: Int) {
        output.split(whereSeparator: \.isNewline).reduce(into: (0, 0)) { totals, line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count >= 2 else { return }
            totals.0 += Int(fields[0]) ?? 0
            totals.1 += Int(fields[1]) ?? 0
        }
    }

    private static func lineCount(at fileURL: URL) -> Int {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return 0 }
        defer { try? handle.close() }

        var newlineCount = 0
        var lastByte: UInt8?
        while let data = try? handle.read(upToCount: 64 * 1024), !data.isEmpty {
            for byte in data {
                if byte == 10 { newlineCount += 1 }
                lastByte = byte
            }
        }
        guard let lastByte else { return 0 }
        return lastByte == 10 ? newlineCount : newlineCount + 1
    }

    private static func runGit(
        _ arguments: [String],
        at directory: URL,
        acceptedExitCodes: Set<Int32> = [0]
    ) throws -> String {
        let process = Process()
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = ["-C", directory.path] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["GIT_CONFIG_GLOBAL"] = "/dev/null"
        environment["GIT_CONFIG_NOSYSTEM"] = "1"
        process.environment = environment
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        try process.run()

        let output = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let error = errorPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard acceptedExitCodes.contains(process.terminationStatus) else {
            let message = String(data: error, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw GitStatusError.commandFailed(message?.isEmpty == false ? message! : "git exited with status \(process.terminationStatus)")
        }
        return String(decoding: output, as: UTF8.self)
    }
}

enum GitStatusError: LocalizedError {
    case notRepository
    case commandFailed(String)

    var errorDescription: String? {
        switch self {
        case .notRepository: "Not a Git repository"
        case .commandFailed(let message): message
        }
    }
}
