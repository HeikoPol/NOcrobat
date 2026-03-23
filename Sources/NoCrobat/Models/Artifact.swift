import Foundation

final class Artifact: ObservableObject, Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var fileURL: String
    var classification: String
    var privacyLevel: String
    var dateAdded: Date
    var dateModified: Date
    var pageCount: Int
    var fileSize: Int64
    var thumbnailPath: String?
    var isOCRProcessed: Bool
    var tagNames: [String]
    var workspaceName: String?

    init(
        name: String,
        fileURL: String,
        classification: String = "General",
        privacyLevel: String = "Standard",
        pageCount: Int = 0,
        fileSize: Int64 = 0
    ) {
        self.id = UUID()
        self.name = name
        self.fileURL = fileURL
        self.classification = classification
        self.privacyLevel = privacyLevel
        self.dateAdded = Date()
        self.dateModified = Date()
        self.pageCount = pageCount
        self.fileSize = fileSize
        self.thumbnailPath = nil
        self.isOCRProcessed = false
        self.tagNames = []
        self.workspaceName = nil
    }

    var url: URL? {
        URL(string: fileURL)
    }

    var fileSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    static func == (lhs: Artifact, rhs: Artifact) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
