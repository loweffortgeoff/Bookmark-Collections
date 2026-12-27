
// Appended to the temporary LibraryRootView source for access to its private state.
extension LibraryRootView {
    @MainActor
    private func prepareScreenshot() async {
        let args = ProcessInfo.processInfo.arguments
        try? await Task.sleep(for: .milliseconds(450))
        #if os(macOS)
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeMain }) else {
            preconditionFailure("Missing library window")
        }
        window.appearance = NSAppearance(named: .darkAqua)
        window.setFrame(NSRect(x: 30, y: 40, width: 1760, height: 1100), display: true)
        func widen(_ view: NSView) {
            if let split = view as? NSSplitView, split.isVertical {
                split.setPosition(238, ofDividerAt: 0)
            } else {
                view.subviews.forEach { widen($0) }
            }
        }
        if let view = window.contentView { widen(view) }
        #endif

        let kinds: [(String, LibraryDestination)] = [
            ("-images", .images), ("-links", .links), ("-snippets", .snippets), ("-favorites", .favorites)
        ]
        let kind = kinds.first { args.contains($0.0) }?.1 ?? .allItems
        if args.contains("-wide") {
            columns = .all
            destination = kind
        } else if args.contains("-sidebar") {
            destination = nil
            columns = .all
        } else {
            columns = .detailOnly
            quickFilter = kind
        }

        let market = args.contains("-market")
        guard market || args.contains("-ridge") else { return }
        try? await Task.sleep(for: .milliseconds(450))
        let title = market ? "Harbor Market" : "Sunset Ridge"
        guard let item = bookmarks.first(where: { $0.title == title }) else {
            preconditionFailure("Missing screenshot subject")
        }
        sheet = .bookmarkInfo(item)
        #if os(macOS)
        if market {
            try? await Task.sleep(for: .seconds(1))
            func scroll(_ view: NSView) {
                if let sc = view as? NSScrollView, let doc = sc.documentView,
                   doc.frame.height > sc.frame.height + 60 {
                    sc.contentView.scroll(to: NSPoint(x: 0, y: doc.frame.height - sc.contentView.bounds.height))
                    sc.reflectScrolledClipView(sc.contentView)
                } else {
                    view.subviews.forEach { scroll($0) }
                }
            }
            if let view = window.attachedSheet?.contentView { scroll(view) }
        }
        #endif
    }
}
