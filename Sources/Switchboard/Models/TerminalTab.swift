import Foundation

struct DuplicateTerminalTab: Identifiable {
    let id: UUID
    let title: String
    let baseTitle: String
    let command: String?
    let sourceTerminalID: UUID
}
