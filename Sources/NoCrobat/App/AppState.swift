import SwiftUI
import PDFKit

enum SidebarItem: Identifiable, Hashable {
    case library
    case editor(url: URL, name: String)
    case binder
    case signatures
    case settings

    var id: String {
        switch self {
        case .library: return "library"
        case .editor(let url, _): return "editor-\(url.absoluteString)"
        case .binder: return "binder"
        case .signatures: return "signatures"
        case .settings: return "settings"
        }
    }

    var label: String {
        switch self {
        case .library: return "Library"
        case .editor(_, let name): return name
        case .binder: return "Binder"
        case .signatures: return "Signatures"
        case .settings: return "Settings"
        }
    }

    var icon: String {
        switch self {
        case .library: return "square.grid.2x2"
        case .editor: return "doc.text"
        case .binder: return "doc.on.doc"
        case .signatures: return "signature"
        case .settings: return "gear"
        }
    }

    static var staticItems: [SidebarItem] {
        [.library, .binder, .signatures, .settings]
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: SidebarItem, rhs: SidebarItem) -> Bool {
        lhs.id == rhs.id
    }
}

enum EditorSubView {
    case editor
    case organizer
}

/// Only truly modal content (forms that overlay everything).
enum ActiveSheet: Identifiable {
    case newSession
    case documentSetup(URL)

    var id: String {
        switch self {
        case .newSession: return "newSession"
        case .documentSetup(let url): return "documentSetup-\(url.absoluteString)"
        }
    }
}

@MainActor
class AppState: ObservableObject {
    @Published var selectedSidebarItem: SidebarItem? = .library
    @Published var activeSheet: ActiveSheet?
    @Published var searchText = ""

    // MARK: - Editor state

    @Published var openEditorURL: URL?
    @Published var openEditorName: String = ""
    @Published var editorSubView: EditorSubView = .editor

    // MARK: - Editor navigation

    func openEditor(url: URL, name: String) {
        openEditorURL = url
        openEditorName = name
        editorSubView = .editor
        selectedSidebarItem = .editor(url: url, name: name)
    }

    func openOrganizer(url: URL, name: String) {
        editorSubView = .organizer
    }

    func navigateBack() {
        switch editorSubView {
        case .organizer:
            editorSubView = .editor
        case .editor:
            closeEditor()
        }
    }

    func closeEditor() {
        openEditorURL = nil
        openEditorName = ""
        editorSubView = .editor
        selectedSidebarItem = .library
    }

    // MARK: - Modal sheets (only for true dialogs)

    func showNewSession() {
        activeSheet = .newSession
    }

    func showDocumentSetup(for url: URL) {
        activeSheet = .documentSetup(url)
    }

    func dismissSheet() {
        activeSheet = nil
    }
}
