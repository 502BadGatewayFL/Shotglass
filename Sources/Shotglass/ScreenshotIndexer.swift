import AppKit
import Foundation
import ImageIO
import Vision

final class ScreenshotIndexer {
    private let index: SQLiteIndex
    private let workQueue = DispatchQueue(label: "Shotglass.Indexer", qos: .utility)
    private let supportedExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tif", "tiff"]

    init(index: SQLiteIndex) {
        self.index = index
    }

    func scan(directory: URL, completion: @escaping @Sendable (Result<Int, Error>) -> Void) {
        workQueue.async {
            do {
                let urls = try FileManager.default.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey],
                    options: [.skipsHiddenFiles]
                )
                let screenshots = urls.filter { self.supportedExtensions.contains($0.pathExtension.lowercased()) }
                var indexedCount = 0

                for url in screenshots {
                    if let item = try self.indexFile(url) {
                        try self.index.upsert(item)
                        indexedCount += 1
                    }
                }
                try self.index.removeMissingFiles()
                completion(.success(indexedCount))
            } catch {
                completion(.failure(error))
            }
        }
    }

    func indexFile(_ url: URL, completion: @escaping @Sendable (Result<Void, Error>) -> Void) {
        workQueue.async {
            do {
                if let item = try self.indexFile(url) {
                    try self.index.upsert(item)
                }
                completion(.success(()))
            } catch {
                completion(.failure(error))
            }
        }
    }

    private func indexFile(_ url: URL) throws -> IndexedScreenshot? {
        guard supportedExtensions.contains(url.pathExtension.lowercased()) else {
            return nil
        }

        let values = try url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey])
        let dimensions = imageDimensions(url: url)
        let text = try recognizeText(in: url)

        return IndexedScreenshot(
            path: url.path,
            filename: url.lastPathComponent,
            createdAt: values.creationDate ?? Date(),
            updatedAt: values.contentModificationDate ?? Date(),
            width: dimensions.width,
            height: dimensions.height,
            fileSize: UInt64(values.fileSize ?? 0),
            ocrText: text
        )
    }

    private func imageDimensions(url: URL) -> (width: Int, height: Int) {
        guard
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            return (0, 0)
        }

        return (
            properties[kCGImagePropertyPixelWidth] as? Int ?? 0,
            properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        )
    }

    private func recognizeText(in url: URL) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["en-US", "de-DE", "it-IT"]

        let handler = VNImageRequestHandler(url: url)
        try handler.perform([request])

        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }
}

extension ScreenshotIndexer: @unchecked Sendable {}
