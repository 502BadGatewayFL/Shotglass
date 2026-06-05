import Foundation

struct ScreenshotItem: Identifiable, Equatable {
    let id: Int64
    let path: String
    let filename: String
    let createdAt: Date
    let updatedAt: Date
    let width: Int
    let height: Int
    let ocrText: String

    var url: URL {
        URL(fileURLWithPath: path)
    }
}

enum SorterPaths {
    static var screenshotsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Screenshots", isDirectory: true)
    }

    static var applicationSupportDirectory: URL {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Shotglass", isDirectory: true)
    }

    static var databaseURL: URL {
        applicationSupportDirectory.appendingPathComponent("index.sqlite")
    }
}
