import AppKit
import Foundation
import ServiceManagement

@MainActor
final class AppState: ObservableObject {
    @Published var query = ""
    @Published var results: [ScreenshotItem] = []
    @Published var selectedItem: ScreenshotItem?
    @Published var statusText = "Starting..."
    @Published var isIndexing = false
    @Published var launchAtLogin = false

    private let index: SQLiteIndex
    private let indexer: ScreenshotIndexer
    private let screenshotDirectory: URL
    private var watcher: ScreenshotWatcher?
    private var searchTask: Task<Void, Never>?

    init() {
        do {
            screenshotDirectory = try ScreenshotSettings.prepareScreenshotFolder()
            index = try SQLiteIndex(url: SorterPaths.databaseURL)
            indexer = ScreenshotIndexer(index: index)
            launchAtLogin = SMAppService.mainApp.status == .enabled
            start()
        } catch {
            fatalError("Could not start Shotglass: \(error.localizedDescription)")
        }
    }

    func start() {
        watcher = ScreenshotWatcher(directory: screenshotDirectory) { [weak self] in
            Task { @MainActor in
                self?.scan()
            }
        }
        watcher?.start()
        scan()
        refreshSearch()
    }

    func scan() {
        isIndexing = true
        statusText = "Indexing screenshots..."
        indexer.scan(directory: screenshotDirectory) { [weak self] result in
            Task { @MainActor in
                guard let self else { return }
                self.isIndexing = false
                switch result {
                case .success(let count):
                    self.statusText = "Indexed \(count) screenshots"
                    self.refreshSearch()
                case .failure(let error):
                    self.statusText = error.localizedDescription
                }
            }
        }
    }

    func refreshSearch() {
        let query = query
        searchTask?.cancel()
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self else { return }
            do {
                let items = try self.index.search(query)
                await MainActor.run {
                    self.results = items
                    if let selectedItem = self.selectedItem,
                       !items.contains(where: { $0.id == selectedItem.id }) {
                        self.selectedItem = items.first
                    } else if self.selectedItem == nil {
                        self.selectedItem = items.first
                    }
                }
            } catch {
                await MainActor.run {
                    self.statusText = error.localizedDescription
                }
            }
        }
    }

    func openFolder() {
        ScreenshotSettings.openScreenshotsFolder()
    }

    func open(_ item: ScreenshotItem) {
        NSWorkspace.shared.open(item.url)
    }

    func reveal(_ item: ScreenshotItem) {
        ScreenshotSettings.revealInFinder(item.url)
    }

    func delete(_ item: ScreenshotItem) {
        do {
            try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
            scan()
        } catch {
            statusText = error.localizedDescription
        }
    }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
                launchAtLogin = false
            } else {
                try SMAppService.mainApp.register()
                launchAtLogin = true
            }
        } catch {
            statusText = error.localizedDescription
        }
    }
}
