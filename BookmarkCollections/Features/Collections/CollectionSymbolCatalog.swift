import Foundation

/// Curated, iOS 18 / macOS 15-safe SF Symbols for user collections.
enum CollectionSymbolCatalog {
    enum Category: String, CaseIterable, Identifiable {
        case suggested = "Suggested"
        case work = "Work"
        case media = "Media"
        case life = "Life"
        case travel = "Travel"

        var id: String { rawValue }
    }

    struct Item: Identifiable, Hashable {
        let name: String
        let label: String
        let category: Category
        let keywords: [String]

        var id: String { name }

        func matches(_ query: String) -> Bool {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return true }
            return label.localizedCaseInsensitiveContains(trimmed)
                || name.localizedCaseInsensitiveContains(trimmed)
                || keywords.contains { $0.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    static let all: [Item] = [
        // Suggested
        Item(name: "folder", label: "Folder (Default)", category: .suggested, keywords: ["default", "collection", "clear"]),
        Item(name: "bookmark", label: "Bookmark", category: .suggested, keywords: ["save", "read", "later"]),
        Item(name: "book", label: "Book", category: .suggested, keywords: ["reading", "articles", "study"]),
        Item(name: "sparkles", label: "Sparkles", category: .suggested, keywords: ["ideas", "inspiration", "ai"]),
        Item(name: "lightbulb", label: "Lightbulb", category: .suggested, keywords: ["ideas", "notes", "tips"]),
        Item(name: "tray", label: "Tray", category: .suggested, keywords: ["inbox", "triage", "queue"]),
        Item(name: "pin", label: "Pin", category: .suggested, keywords: ["pinned", "important"]),
        Item(name: "tag", label: "Tag", category: .suggested, keywords: ["label", "topic"]),
        Item(name: "archivebox", label: "Archive", category: .suggested, keywords: ["reference", "storage"]),
        Item(name: "heart", label: "Heart", category: .suggested, keywords: ["love", "likes", "wishlist"]),

        // Work & Dev
        Item(name: "laptopcomputer", label: "Laptop", category: .work, keywords: ["mac", "computer", "tech", "dev"]),
        Item(name: "terminal", label: "Terminal", category: .work, keywords: ["code", "cli", "dev", "programming"]),
        Item(name: "hammer", label: "Hammer", category: .work, keywords: ["build", "tools", "engineering"]),
        Item(name: "wrench.and.screwdriver", label: "Tools", category: .work, keywords: ["utilities", "fix", "hardware"]),
        Item(name: "briefcase", label: "Briefcase", category: .work, keywords: ["job", "career", "office"]),
        Item(name: "doc.text", label: "Document", category: .work, keywords: ["docs", "reference", "writing"]),
        Item(name: "cpu", label: "Chip", category: .work, keywords: ["hardware", "ai", "computer"]),
        Item(name: "network", label: "Network", category: .work, keywords: ["web", "internet", "links"]),
        Item(name: "paintbrush", label: "Paintbrush", category: .work, keywords: ["design", "art", "ui"]),
        Item(name: "chart.bar", label: "Chart", category: .work, keywords: ["finance", "data", "metrics"]),

        // Reading & Media
        Item(name: "newspaper", label: "Newspaper", category: .media, keywords: ["news", "articles", "press"]),
        Item(name: "film", label: "Film", category: .media, keywords: ["movies", "video", "watch"]),
        Item(name: "tv", label: "TV", category: .media, keywords: ["shows", "streaming", "watch"]),
        Item(name: "music.note", label: "Music", category: .media, keywords: ["songs", "audio", "playlists"]),
        Item(name: "headphones", label: "Headphones", category: .media, keywords: ["podcasts", "audio", "listen"]),
        Item(name: "camera", label: "Camera", category: .media, keywords: ["photos", "photography", "images"]),
        Item(name: "photo", label: "Photo", category: .media, keywords: ["images", "gallery", "visual"]),
        Item(name: "gamecontroller", label: "Game Controller", category: .media, keywords: ["games", "gaming", "play"]),
        Item(name: "mic", label: "Microphone", category: .media, keywords: ["podcast", "talk", "voice"]),
        Item(name: "quote.bubble", label: "Quote", category: .media, keywords: ["snippets", "quotes", "social"]),

        // Home & Life
        Item(name: "house", label: "Home", category: .life, keywords: ["house", "living", "diy"]),
        Item(name: "gift", label: "Gift", category: .life, keywords: ["presents", "ideas", "shopping"]),
        Item(name: "cart", label: "Shopping Cart", category: .life, keywords: ["buy", "wishlist", "store"]),
        Item(name: "fork.knife", label: "Food & Recipes", category: .life, keywords: ["recipes", "cooking", "restaurants"]),
        Item(name: "cup.and.saucer", label: "Coffee", category: .life, keywords: ["cafe", "tea", "drinks"]),
        Item(name: "pawprint", label: "Pets", category: .life, keywords: ["cat", "dog", "animals"]),
        Item(name: "leaf", label: "Nature", category: .life, keywords: ["garden", "plants", "outdoors"]),
        Item(name: "figure.run", label: "Fitness", category: .life, keywords: ["health", "workout", "sports"]),
        Item(name: "graduationcap", label: "Learning", category: .life, keywords: ["school", "courses", "education"]),
        Item(name: "dollarsign.circle", label: "Money", category: .life, keywords: ["budget", "finance", "deals"]),

        // Travel & Fun
        Item(name: "airplane", label: "Airplane", category: .travel, keywords: ["trips", "flights", "vacation"]),
        Item(name: "map", label: "Map", category: .travel, keywords: ["places", "directions", "explore"]),
        Item(name: "car", label: "Car", category: .travel, keywords: ["drive", "roadtrip", "auto"]),
        Item(name: "bicycle", label: "Bicycle", category: .travel, keywords: ["bike", "cycling", "commute"]),
        Item(name: "tent", label: "Camping", category: .travel, keywords: ["outdoors", "hiking", "nature"]),
        Item(name: "globe", label: "Globe", category: .travel, keywords: ["world", "international", "travel"]),
        Item(name: "sun.max", label: "Sun", category: .travel, keywords: ["summer", "weather", "beach"]),
        Item(name: "star", label: "Star", category: .travel, keywords: ["top", "best", "picks"])
    ]

    static func items(in category: Category?, searchText: String) -> [Item] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return all.filter { $0.matches(trimmed) }
        }
        guard let category else { return all }
        return all.filter { $0.category == category }
    }
}
