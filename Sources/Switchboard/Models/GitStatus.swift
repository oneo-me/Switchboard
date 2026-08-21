import Foundation

struct GitStatus: Equatable, Sendable {
    let branch: String
    let additions: Int
    let deletions: Int
}

enum GitStatusState: Equatable {
    case loading
    case loaded(GitStatus)
    case notRepository
    case failed(String)
}
