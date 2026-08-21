import Foundation

struct SessionKey: Hashable, Sendable {
    let projectID: UUID
    let terminalID: UUID
}
