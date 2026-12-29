/// Shared by the app, Share and widgets. Keep in sync with the signed products.
enum TuckedIdentity {
    #if TUCKED_MAC_SCREENSHOTS
    static let appID = "com.loweffortapps.BookmarkCollections.Screenshots"
    static let scheme = "com.loweffortapps.tucked.screenshots"
    static let myTucksKind = "MyTucks.Screenshots"
    #elseif os(macOS) && DEBUG
    static let appID = "com.loweffortapps.BookmarkCollections.Testing"
    static let scheme = "com.loweffortapps.tucked.testing"
    static let myTucksKind = "MyTucks.Testing"
    #else
    static let appID = "com.loweffortapps.BookmarkCollections"
    static let scheme = "com.loweffortapps.tucked"
    static let myTucksKind = "MyTucks"
    #endif

    static let group = "group." + appID
}
