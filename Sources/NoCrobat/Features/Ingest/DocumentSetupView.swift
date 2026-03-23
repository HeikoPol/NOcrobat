import SwiftUI

struct DocumentSetupView: View {
    let fileURL: URL
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var dataStore: DataStore
    @Environment(\.dismiss) private var dismiss

    @State private var documentName: String = ""
    @State private var classification: String = "General"
    @State private var privacyLevel: String = "Standard"
    @State private var newTagName: String = ""
    @State private var selectedTags: Set<String> = []

    let classifications = ["General", "Legal", "Financial", "Medical", "Personal", "Business", "Academic", "Government"]
    let privacyLevels = ["Public", "Standard", "Confidential", "Restricted"]

    var body: some View {
        VStack(spacing: Theme.spacingLG) {
            HStack {
                Text("Document Setup")
                    .font(Theme.titleFont)
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Button(action: { appState.dismissSheet() }) {
                    Image(systemName: "xmark").foregroundColor(Theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: Theme.spacingMD) {
                // Name
                VStack(alignment: .leading, spacing: Theme.spacingXS) {
                    Text("Document Name")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textMuted)
                    TextField("Enter name", text: $documentName)
                        .textFieldStyle(.plain)
                        .font(Theme.bodyFont)
                        .padding(Theme.spacingSM)
                        .background(Theme.surfaceLight)
                        .cornerRadius(Theme.cornerRadius)
                }

                // Classification
                VStack(alignment: .leading, spacing: Theme.spacingXS) {
                    Text("Classification")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textMuted)
                    Picker("", selection: $classification) {
                        ForEach(classifications, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                }

                // Privacy
                VStack(alignment: .leading, spacing: Theme.spacingXS) {
                    Text("Privacy Level")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textMuted)
                    Picker("", selection: $privacyLevel) {
                        ForEach(privacyLevels, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                // Tags
                VStack(alignment: .leading, spacing: Theme.spacingSM) {
                    Text("Tags")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textMuted)

                    if !dataStore.tags.isEmpty {
                        FlowLayout(spacing: Theme.spacingXS) {
                            ForEach(dataStore.tags) { tag in
                                TagChip(
                                    name: tag.name,
                                    color: selectedTags.contains(tag.name) ? Theme.accent : Theme.textMuted
                                )
                                .onTapGesture {
                                    if selectedTags.contains(tag.name) {
                                        selectedTags.remove(tag.name)
                                    } else {
                                        selectedTags.insert(tag.name)
                                    }
                                }
                            }
                        }
                    }

                    HStack {
                        TextField("New tag", text: $newTagName)
                            .textFieldStyle(.plain)
                            .font(Theme.bodyFont)
                            .padding(Theme.spacingSM)
                            .background(Theme.surfaceLight)
                            .cornerRadius(Theme.cornerRadius)

                        Button(action: addTag) {
                            Image(systemName: "plus").foregroundColor(Theme.accent)
                        }
                        .buttonStyle(.plain)
                        .disabled(newTagName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }

            Spacer()

            HStack {
                ActionButton(title: "Skip", style: .ghost) { appState.dismissSheet() }
                Spacer()
                ActionButton(title: "Save", icon: "checkmark") { save() }
            }
        }
        .padding(Theme.spacingXL)
        .frame(width: 500, height: 550)
        .background(Theme.surface)
        .onAppear {
            documentName = fileURL.deletingPathExtension().lastPathComponent
        }
    }

    private func addTag() {
        let name = newTagName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        dataStore.addTag(Tag(name: name))
        selectedTags.insert(name)
        newTagName = ""
    }

    private func save() {
        let urlString = fileURL.absoluteString
        if let artifact = dataStore.artifacts.first(where: { $0.fileURL == urlString }) {
            artifact.name = documentName
            artifact.classification = classification
            artifact.privacyLevel = privacyLevel
            artifact.dateModified = Date()
            artifact.tagNames = Array(selectedTags)
            dataStore.updateArtifact(artifact)
        }
        appState.dismissSheet()
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y), proposal: .unspecified)
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var positions: [CGPoint] = []
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth, currentX > 0 {
                currentX = 0
                currentY += lineHeight + spacing
                lineHeight = 0
            }
            positions.append(CGPoint(x: currentX, y: currentY))
            lineHeight = max(lineHeight, size.height)
            currentX += size.width + spacing
            maxX = max(maxX, currentX)
        }

        return (CGSize(width: maxX, height: currentY + lineHeight), positions)
    }
}
