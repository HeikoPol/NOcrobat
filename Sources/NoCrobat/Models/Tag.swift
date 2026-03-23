import Foundation

final class Tag: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var colorHex: String

    init(name: String, colorHex: String = "4F46E5") {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
    }

    static func == (lhs: Tag, rhs: Tag) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
