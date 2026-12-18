import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(Storefront.self) private var storefront
    @Environment(SyncHealthMonitor.self) private var syncHealth
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Bindable var files: SettingsFilePresentation
    let onPaywall: () -> Void

    @State private var exportDocument: ExportFileDocument?
    @State private var exportType: UTType = .json
    @State private var exportFilename = "Tucked Bookmarks"
    @State private var errorMessage: String?
    @State private var showsBrokenLinkCheck = false
    #if os(macOS)
    @AppStorage(MenuBarPreference.showsItemKey) private var showsMenuBarItem = true
    #endif

    var body: some View {
        NavigationStack {
            Form {
                if storefront.isUnlocked {
                    Section { ProBadgeRow() }
                } else if PaywallConfiguration.isEnabled {
                    Section("Tucked for Life") {
                        Button("Unlock Tucked for Life", systemImage: "lock.open", action: onPaywall)
                            .accessibilityIdentifier("settings.unlock")
                        Button("Restore Purchases", systemImage: "arrow.clockwise") {
                            Task { await storefront.restorePurchases() }
                        }
                        .accessibilityIdentifier("settings.restorePurchases")
                        if let message = storefront.errorMessage {
                            Text(message)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Button("Import Links", systemImage: "square.and.arrow.down", action: beginImport)
                        .accessibilityIdentifier("settings.importLinks")
                    Button("Export HTML", systemImage: "safari", action: exportHTML)
                        .accessibilityIdentifier("settings.exportHTML")
                        .disabled(files.isPreparingExport)
                    Button("Export JSON", systemImage: "archivebox", action: exportJSON)
                        .accessibilityIdentifier("settings.exportJSON")
                        .disabled(files.isPreparingExport)
                    Button("Check for Broken Links", systemImage: "checklist") {
                        showsBrokenLinkCheck = true
                    }
                    .accessibilityIdentifier("settings.checkBrokenLinks")
                } header: {
                    Text("Library Data")
                } footer: {
                    Text("HTML exports links for other browsers. JSON backs up links, snippets, and images.")
                }

                #if os(macOS)
                Section {
                    Toggle("Show Tucked in Menu Bar", isOn: $showsMenuBarItem)
                        .accessibilityIdentifier("settings.showMenuBarItem")
                } header: {
                    Text("Menu Bar")
                } footer: {
                    Text("Tucked stays in the Dock when the menu bar item is hidden.")
                }
                #endif

                Section("iCloud") {
                    Label(syncHealth.status.title, systemImage: syncHealth.status.systemImage)
                        .accessibilityIdentifier("settings.syncStatus")
                    LabeledContent("Last iCloud push", value: SyncHealthMonitor.formattedTimestamp(syncHealth.lastPushDate))
                        .accessibilityIdentifier("settings.syncLastPush")
                    LabeledContent("Last iCloud pull", value: SyncHealthMonitor.formattedTimestamp(syncHealth.lastPullDate))
                        .accessibilityIdentifier("settings.syncLastPull")
                    Text("Shows iCloud account availability and the last sync activity observed by Tucked on this device. Bookmark changes are saved locally first and mirrored by iCloud when available.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                WeAlsoMakeSection()

                Section("About") {
                    versionRow
                    Link(destination: LowEffortApps.tuckedWriteReviewURL) {
                        Label {
                            Text("Rate & Review")
                        } icon: {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.yellow)
                        }
                    }
                    .accessibilityIdentifier("settings.rateReview")
                    ForEach(AboutLink.allCases) { link in
                        Link(destination: link.url) {
                            Label(link.title, systemImage: link.systemImage)
                        }
                        .accessibilityIdentifier(link.accessibilityIdentifier)
                    }
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, idealWidth: 520, minHeight: 480, idealHeight: 500)
        #endif
        #if DEBUG
        .onAppear(perform: showUITestImportSummary)
        #endif
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            syncHealth.start()
            await syncHealth.refresh()
        }
        .fileImporter(
            isPresented: $files.isImporting,
            allowedContentTypes: [.plainText, .json],
            allowsMultipleSelection: false,
            onCompletion: importFiles
        )
        .fileExporter(
            isPresented: $files.isExporting,
            document: exportDocument,
            contentType: exportType,
            defaultFilename: exportFilename,
            onCompletion: handleExportCompletion
        )
        .sheet(isPresented: $showsBrokenLinkCheck) {
            BrokenLinkCheckView()
        }
        .sheet(isPresented: importSummaryPresented) {
            if let summary = files.importSummary {
                ImportSummaryView(summary: summary)
            }
        }
        .alert("Couldn’t Complete Data Operation", isPresented: errorPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "Try again.")
        }
    }

    private var versionRow: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout())
        return layout {
            Text("Version")
            if !dynamicTypeSize.isAccessibilitySize { Spacer() }
            Text(verbatim: "\(version) (\(build))")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.version")
    }

    private func beginImport() {
        files.isImporting = true
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        do {
            let url = try result.get().first
            guard let url else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            if url.pathExtension.localizedCaseInsensitiveCompare("json") == .orderedSame {
                files.importSummary = try LibraryImportService(context: modelContext).importJSON(data)
            } else {
                guard let text = String(data: data, encoding: .utf8) else {
                    throw SettingsDataError.invalidTextEncoding
                }
                files.importSummary = try LibraryImportService(context: modelContext).importText(text)
            }
        } catch {
            if error as? BookmarkRepository.LimitError == .limitReached {
                onPaywall()
            } else {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func exportHTML() {
        Task {
            await prepareExport(type: .html, filename: "Tucked Bookmarks.html") {
                try LibraryExportService(context: modelContext).exportHTML()
            }
        }
    }

    private func exportJSON() {
        Task {
            await prepareExport(type: .json, filename: "Tucked Backup.json") {
                try await LibraryExportService(context: modelContext).exportJSON()
            }
        }
    }

    private func prepareExport(type: UTType, filename: String, data: () async throws -> Data) async {
        // A JSON export with images takes a moment; a second tap must not
        // start a second export or reopen the save sheet.
        guard !files.isPreparingExport else { return }
        files.isPreparingExport = true
        defer { files.isPreparingExport = false }
        do {
            exportDocument = ExportFileDocument(data: try await data(), contentType: type)
            exportType = type
            exportFilename = filename
            files.isExporting = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleExportCompletion(_ result: Result<URL, Error>) {
        if case let .failure(error) = result {
            errorMessage = error.localizedDescription
        }
        exportDocument = nil
    }

    #if DEBUG
    /// UI tests cannot drive the system file panel. This shows the summary a
    /// finished import leaves, once per launch, so widget routes can be checked over it.
    private static var didShowUITestImportSummary = false

    private func showUITestImportSummary() {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-ui-testing"), arguments.contains("-ui-test-import-summary"),
              !Self.didShowUITestImportSummary else { return }
        Self.didShowUITestImportSummary = true
        files.importSummary = ImportSummary(newCount: 1)
    }
    #endif

    private var importSummaryPresented: Binding<Bool> {
        Binding(
            get: { files.importSummary != nil },
            set: { if !$0 { files.importSummary = nil } }
        )
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }
}

enum AboutLink: String, CaseIterable, Identifiable {
    case privacyPolicy = "https://www.loweffortapps.app/privacy/"
    case support = "https://www.loweffortapps.app/support/"
    case website = "https://www.loweffortapps.app/"

    var id: String { rawValue }

    var url: URL {
        guard let url = URL(string: rawValue) else {
            preconditionFailure("About link is not a URL: \(rawValue)")
        }
        return url
    }

    var title: String {
        switch self {
        case .privacyPolicy: "Privacy Policy"
        case .support: "Support"
        case .website: "Low Effort Apps"
        }
    }

    var systemImage: String {
        switch self {
        case .privacyPolicy: "hand.raised"
        case .support: "questionmark.circle"
        case .website: "globe"
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .privacyPolicy: "settings.privacyPolicy"
        case .support: "settings.support"
        case .website: "settings.website"
        }
    }
}

private struct ExportFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    static var writableContentTypes: [UTType] { [.html, .json] }

    let data: Data
    let contentType: UTType

    init(data: Data, contentType: UTType) {
        self.data = data
        self.contentType = contentType
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        contentType = configuration.contentType
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private enum SettingsDataError: LocalizedError {
    case invalidTextEncoding

    var errorDescription: String? {
        "The selected text file is not valid UTF-8."
    }
}
