import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var appState: AppState

    var sidebarItems: [SidebarItem] {
        var items: [SidebarItem] = [.library]
        if let url = appState.openEditorURL {
            items.append(.editor(url: url, name: appState.openEditorName))
        }
        items.append(contentsOf: [.binder, .signatures, .settings])
        return items
    }

    var body: some View {
        List(sidebarItems, selection: $appState.selectedSidebarItem) { item in
            Label(item.label, systemImage: item.icon)
                .foregroundColor(appState.selectedSidebarItem == item ? Theme.accent : Theme.textSecondary)
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button(action: { appState.showNewSession() }) {
                    Image(systemName: "plus")
                }
                .help("New Session")
            }
        }
    }
}
