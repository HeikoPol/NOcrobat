import Foundation

final class Workspace: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var dateCreated: Date

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.dateCreated = Date()
    }

    static func == (lhs: Workspace, rhs: Workspace) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
