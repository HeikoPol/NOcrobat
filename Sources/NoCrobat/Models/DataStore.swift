import Foundation
import Combine

@MainActor
final class DataStore: ObservableObject {
    static let shared = DataStore()

    @Published var artifacts: [Artifact] = []
    @Published var tags: [Tag] = []
    @Published var workspaces: [Workspace] = []

    private let storeURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("NoCrobat")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storeURL = dir.appendingPathComponent("datastore.json")
        load()
    }

    // MARK: - Artifact CRUD

    func addArtifact(_ artifact: Artifact) {
        artifacts.append(artifact)
        save()
    }

    func deleteArtifact(_ artifact: Artifact) {
        artifacts.removeAll { $0.id == artifact.id }
        save()
    }

    func updateArtifact(_ artifact: Artifact) {
        if let index = artifacts.firstIndex(where: { $0.id == artifact.id }) {
            artifacts[index] = artifact
        }
        save()
    }

    // MARK: - Tag CRUD

    func addTag(_ tag: Tag) {
        if !tags.contains(where: { $0.name == tag.name }) {
            tags.append(tag)
            save()
        }
    }

    func deleteTag(_ tag: Tag) {
        tags.removeAll { $0.id == tag.id }
        save()
    }

    // MARK: - Workspace CRUD

    func addWorkspace(_ workspace: Workspace) {
        workspaces.append(workspace)
        save()
    }

    // MARK: - Persistence

    private struct StoreData: Codable {
        var artifacts: [Artifact]
        var tags: [Tag]
        var workspaces: [Workspace]
    }

    func save() {
        let data = StoreData(artifacts: artifacts, tags: tags, workspaces: workspaces)
        do {
            let encoded = try JSONEncoder().encode(data)
            try encoded.write(to: storeURL, options: .atomic)
        } catch {
            print("DataStore save failed: \(error)")
        }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: storeURL.path),
              let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode(StoreData.self, from: data) else {
            return
        }
        artifacts = decoded.artifacts
        tags = decoded.tags
        workspaces = decoded.workspaces
    }
}
