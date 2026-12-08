import SwiftData
import SwiftUI

struct CollectionEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme

    let collection: BookmarkCollection?
    @State private var name: String
    @State private var selectedSymbolName: String?
    @State private var selectedCategory: CollectionSymbolCatalog.Category? = .suggested
    @State private var searchText = ""
    @State private var errorMessage: String?

    init(collection: BookmarkCollection? = nil) {
        self.collection = collection
        _name = State(initialValue: collection?.name ?? "")
        _selectedSymbolName = State(initialValue: BookmarkCollection.normalizedSymbolName(collection?.symbolName))
    }

    private var previewSymbolName: String {
        selectedSymbolName ?? BookmarkCollection.defaultSymbolName
    }

    private var visibleSymbols: [CollectionSymbolCatalog.Item] {
        CollectionSymbolCatalog.items(in: selectedCategory, searchText: searchText)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        iconPreview
                        TextField("Name", text: $name, prompt: Text("Collection name"))
                            .labelsHidden()
                            .font(.title3.weight(.semibold))
                            .textFieldStyle(.plain)
                            .accessibilityLabel("Name")
                            .accessibilityIdentifier("collectionEditor.name")
                    }
                    .padding(.vertical, 2)
                }

                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search icons", text: $searchText)
                            .textFieldStyle(.plain)
                            .accessibilityIdentifier("collectionEditor.symbolSearch")
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Clear icon search")
                        }
                    }

                    if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        categoryStrip
                    }

                    if visibleSymbols.isEmpty {
                        Text("No matching icons.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 12)
                    } else {
                        symbolGrid
                    }
                } header: {
                    HStack {
                        Text("Icon")
                        Spacer()
                        if selectedSymbolName != nil {
                            Button("Use Default") {
                                selectedSymbolName = nil
                            }
                            .font(.caption.weight(.medium))
                            .buttonStyle(.plain)
                            .foregroundStyle(.tint)
                            .accessibilityIdentifier("collectionEditor.clearIcon")
                        }
                    }
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle(collection == nil ? "New Collection" : "Edit Collection")
            .accessibilityIdentifier("collectionEditor")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("collectionEditor.save")
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }

    private var iconPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(TuckedTheme.accent.opacity(colorScheme == .dark ? 0.24 : 0.14))
            Image(systemName: previewSymbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(TuckedTheme.accent)
        }
        .frame(width: 40, height: 40)
        .accessibilityHidden(true)
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                categoryChip(title: "All", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(CollectionSymbolCatalog.Category.allCases) { category in
                    categoryChip(title: category.rawValue, isSelected: selectedCategory == category) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(isSelected ? TuckedTheme.accent : Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06))
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var symbolGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 42, maximum: 52), spacing: 8)],
            spacing: 8
        ) {
            ForEach(visibleSymbols) { item in
                let isSelected = previewSymbolName == item.name
                Button {
                    selectedSymbolName = BookmarkCollection.normalizedSymbolName(item.name)
                } label: {
                    Image(systemName: item.name)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isSelected ? Color.white : TuckedTheme.accent)
                        .frame(width: 42, height: 42)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? TuckedTheme.accent : Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(
                                    isSelected ? TuckedTheme.accent : Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.07),
                                    lineWidth: 0.75
                                )
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.label)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("collectionEditor.symbol.\(item.name)")
            }
        }
        .padding(.vertical, 4)
    }

    private func save() {
        do {
            let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let repository = CollectionRepository(context: modelContext)
            if let collection {
                try repository.update(collection, name: value, symbolName: selectedSymbolName)
            } else {
                _ = try repository.create(name: value, symbolName: selectedSymbolName)
            }
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
