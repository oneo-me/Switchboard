import Foundation

struct AppConfiguration: Codable, Equatable {
    var projects: [ProjectDefinition] = []
    var assistants: [AssistantDefinition] = []
}

struct ProjectDefinition: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let path: String

    init(id: UUID = UUID(), name: String, path: String) {
        self.id = id
        self.name = name
        self.path = path
    }
}

struct AssistantDefinition: Codable, Equatable, Identifiable {
    let id: UUID
    let name: String
    let command: String

    init(id: UUID = UUID(), name: String, command: String) {
        self.id = id
        self.name = name
        self.command = command
    }
}

