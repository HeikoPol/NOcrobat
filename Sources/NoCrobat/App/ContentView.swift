import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            detailView
        }
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .sheet(item: $appState.activeSheet) { sheet in
            sheetContent(for: sheet)
        }
    }

    @ViewBuilder
    private func sheetContent(for sheet: ActiveSheet) -> some View {
        switch sheet {
        case .newSession:
            NewSessionView()
                .environmentObject(appState)
                .environmentObject(dataStore)

        case .documentSetup(let url):
            DocumentSetupView(fileURL: url)
                .environmentObject(appState)
                .environmentObject(dataStore)
        }
    }

    @ViewBuilder
    private var detailView: some View {
        switch appState.selectedSidebarItem {
        case .library:
            LibraryView()
                .environmentObject(appState)
                .environmentObject(dataStore)
        case .editor(let url, let name):
            editorDetailView(url: url, name: name)
        case .binder:
            BinderView()
                .environmentObject(appState)
                .environmentObject(dataStore)
        case .signatures:
            SignatureStudioView()
                .environmentObject(appState)
        case .settings:
            SettingsView()
        case nil:
            Text("Select an item from the sidebar")
                .foregroundColor(Theme.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.background)
        }
    }

    @ViewBuilder
    private func editorDetailView(url: URL, name: String) -> some View {
        switch appState.editorSubView {
        case .editor:
            EditorView(fileURL: url, artifactName: name)
                .environmentObject(appState)
                .environmentObject(dataStore)
        case .organizer:
            OrganizerView(fileURL: url, artifactName: name)
                .environmentObject(appState)
                .environmentObject(dataStore)
        }
    }
}
