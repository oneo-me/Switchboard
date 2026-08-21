import Foundation

enum TerminalTab: Identifiable {
    case assistant(AssistantDefinition)
    case duplicate(DuplicateTerminalTab)

    var id: UUID {
        switch self {
        case .assistant(let assistant): assistant.id
        case .duplicate(let duplicate): duplicate.id
        }
    }

    var title: String {
        switch self {
        case .assistant(let assistant): assistant.name
        case .duplicate(let duplicate): duplicate.title
        }
    }

    var baseTitle: String {
        switch self {
        case .assistant(let assistant): assistant.name
        case .duplicate(let duplicate): duplicate.baseTitle
        }
    }

    var command: String {
        switch self {
        case .assistant(let assistant): assistant.command
        case .duplicate(let duplicate): duplicate.command
        }
    }

    var sourceTerminalID: UUID {
        switch self {
        case .assistant(let assistant): assistant.id
        case .duplicate(let duplicate): duplicate.sourceTerminalID
        }
    }

    var isDuplicate: Bool {
        if case .duplicate = self {
            return true
        }
        return false
    }
}

struct DuplicateTerminalTab: Identifiable {
    let id: UUID
    let title: String
    let baseTitle: String
    let command: String
    let sourceTerminalID: UUID
}
