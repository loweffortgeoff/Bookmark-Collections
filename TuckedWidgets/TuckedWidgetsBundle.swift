import SwiftUI
import WidgetKit

@main
struct TuckedWidgetsBundle: WidgetBundle {
    var body: some Widget {
        QuickTuckWidget()
        if #available(iOS 18.0, macOS 26.0, *) {
            SearchControl()
            AddLinkControl()
            AddPhotosControl()
            AddScreenshotsControl()
            NewSnippetControl()
        }
    }
}
