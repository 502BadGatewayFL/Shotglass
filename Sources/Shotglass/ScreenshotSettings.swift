import AppKit
import Foundation

enum ScreenshotSettings {
    static func prepareScreenshotFolder() throws -> URL {
        let folder = SorterPaths.screenshotsDirectory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try setMacOSScreenshotLocation(folder)
        return folder
    }

    static func openScreenshotsFolder() {
        NSWorkspace.shared.open(SorterPaths.screenshotsDirectory)
    }

    static func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private static func setMacOSScreenshotLocation(_ folder: URL) throws {
        let current = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")
        if current == folder.path {
            return
        }

        let defaults = Process()
        defaults.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        defaults.arguments = ["write", "com.apple.screencapture", "location", folder.path]
        try defaults.run()
        defaults.waitUntilExit()

        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        kill.arguments = ["SystemUIServer"]
        try? kill.run()
    }
}
