import SwiftUI

struct QuickFilterBar: View {
    @Environment(\.colorScheme) private var scheme
    @Binding var selection: LibraryDestination

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    ForEach(LibraryDestination.quickFilters, id: \.self) { filter in
                        let selected = selection == filter
                        Button {
                            selection = filter
                        } label: {
                            Text(filter == .allItems ? "All" : LocalizedStringKey(filter.title))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize()
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .foregroundStyle(selected ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                                .background(selected ? TuckedTheme.accent : .clear, in: Capsule())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("filter." + filter.accessibilityIdentifier)
                        .id(filter)
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollIndicators(.hidden)
            .onChange(of: selection) { _, value in proxy.scrollTo(value) }
        }
    }
}

enum LibraryDensity: String, CaseIterable {
    case compact, comfortable, large
    static let key = "library.gridDensity"

    @MainActor static var supported: Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad
        #endif
    }

    var title: LocalizedStringKey {
        switch self {
        case .compact: "Compact"
        case .comfortable: "Comfortable"
        case .large: "Large"
        }
    }

    var widths: ClosedRange<CGFloat> {
        #if os(macOS)
        switch self {
        case .compact: 184...232
        case .comfortable: 240...300
        case .large: 304...380
        }
        #else
        switch self {
        case .compact: 134...168
        case .comfortable: 160...210
        case .large: 216...284
        }
        #endif
    }
}
