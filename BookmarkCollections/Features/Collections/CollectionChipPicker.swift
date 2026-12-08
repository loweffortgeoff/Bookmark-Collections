import SwiftUI

/// Compact icon-and-name chips for assigning a bookmark's collection in the Info sheet.
struct CollectionChipPicker: View {
    @Environment(\.colorScheme) private var colorScheme
    let collections: [BookmarkCollection]
    @Binding var selection: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Collection")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            WrappingChipLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                chip(
                    title: "None",
                    symbolName: "circle.dashed",
                    isSelected: selection == nil,
                    identifier: "info.collectionChip.none"
                ) {
                    selection = nil
                }

                ForEach(collections, id: \.persistentModelID) { collection in
                    let isSelected = selection == collection.id
                    chip(
                        title: collection.name,
                        symbolName: collection.resolvedSymbolName,
                        isSelected: isSelected,
                        identifier: "info.collectionChip.\(collection.id.uuidString)"
                    ) {
                        selection = isSelected ? nil : collection.id
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func chip(
        title: String,
        symbolName: String,
        isSelected: Bool,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                action()
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.white : TuckedTheme.accent)
                Text(title)
                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? TuckedTheme.accent
                            : Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.05)
                    )
            )
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? TuckedTheme.accent
                            : Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.09),
                        lineWidth: 0.75
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

/// Simple left-aligned flow layout for wrapping chips across lines.
private struct WrappingChipLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if x > 0 && x + size.width > maxWidth {
                maxRowWidth = max(maxRowWidth, x - horizontalSpacing)
                x = 0
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
        maxRowWidth = max(maxRowWidth, max(0, x - horizontalSpacing))
        return CGSize(
            width: proposal.width ?? maxRowWidth,
            height: y + rowHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height)
            )
            x += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
