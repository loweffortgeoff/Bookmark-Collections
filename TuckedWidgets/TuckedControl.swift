import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 18.0, macOS 26.0, *)
protocol TuckedControl: ControlWidget {
    var target: TuckedControlTarget { get }
}

@available(iOS 18.0, macOS 26.0, *)
extension TuckedControl {

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.loweffortapps.BookmarkCollections." + target.kindSuffix) {
            ControlWidgetButton(action: OpenTuckedIntent(target: target)) {
                Label { Text(target.galleryTitle) } icon: { Image(systemName: target.symbol) }
            }
        }
        .displayName(target.galleryTitle)
        .description(target.galleryDescription)
    }
}

extension TuckedControlTarget {
    // Preserve the original Search kind for existing placements.
    fileprivate var kindSuffix: String {
        switch self {
        case .addLink: "AddLink"
        case .addPhotos: "AddPhotos"
        case .addScreenshots: "AddScreenshots"
        case .newSnippet: "NewSnippet"
        case .search: "Search"
        }
    }

    fileprivate var galleryTitle: LocalizedStringResource {
        switch self {
        case .addLink: "Add Link"
        case .addPhotos: "Add Photos"
        case .addScreenshots: "Add Screenshots"
        case .newSnippet: "New Snippet"
        case .search: "Search Tucked"
        }
    }

    fileprivate var galleryDescription: LocalizedStringResource {
        switch self {
        case .addLink: "Open a new link in Tucked for review before saving."
        case .addPhotos: "Choose photos to save in Tucked."
        case .addScreenshots: "Choose screenshots to save in Tucked."
        case .newSnippet: "Start a blank text snippet in Tucked."
        case .search: "Opens Tucked ready to search."
        }
    }

    var quickTuckLabel: LocalizedStringResource {
        switch self {
        case .addLink: "Add Link"
        case .addPhotos: "Add Photos"
        case .addScreenshots: "Add Screenshots"
        case .newSnippet: "New Snippet"
        case .search: "Search"
        }
    }

    var accessibilityLabel: LocalizedStringResource {
        galleryTitle
    }

    var symbol: String {
        switch self {
        case .addLink: "link.badge.plus"
        case .addPhotos: "photo.on.rectangle"
        case .addScreenshots: "viewfinder"
        case .newSnippet: "square.and.pencil"
        case .search: "magnifyingglass"
        }
    }
}

@available(iOS 18.0, macOS 26.0, *)
struct SearchControl: TuckedControl {
    let target = TuckedControlTarget.search
}

@available(iOS 18.0, macOS 26.0, *)
struct AddLinkControl: TuckedControl {
    let target = TuckedControlTarget.addLink
}

@available(iOS 18.0, macOS 26.0, *)
struct AddPhotosControl: TuckedControl {
    let target = TuckedControlTarget.addPhotos
}

@available(iOS 18.0, macOS 26.0, *)
struct AddScreenshotsControl: TuckedControl {
    let target = TuckedControlTarget.addScreenshots
}

@available(iOS 18.0, macOS 26.0, *)
struct NewSnippetControl: TuckedControl {
    let target = TuckedControlTarget.newSnippet
}
