import Foundation
import SQLite3

final class SQLiteIndex {
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "Shotglass.SQLiteIndex")

    init(url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        if sqlite3_open(url.path, &db) != SQLITE_OK {
            throw SQLiteError.open(message: lastErrorMessage)
        }

        try execute("""
        PRAGMA journal_mode = WAL;
        CREATE TABLE IF NOT EXISTS screenshots (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            path TEXT NOT NULL UNIQUE,
            filename TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            width INTEGER NOT NULL,
            height INTEGER NOT NULL,
            file_size INTEGER NOT NULL,
            ocr_text TEXT NOT NULL DEFAULT ''
        );
        CREATE VIRTUAL TABLE IF NOT EXISTS screenshots_fts USING fts5(
            filename,
            ocr_text,
            content='screenshots',
            content_rowid='id'
        );
        CREATE TRIGGER IF NOT EXISTS screenshots_ai AFTER INSERT ON screenshots BEGIN
            INSERT INTO screenshots_fts(rowid, filename, ocr_text)
            VALUES (new.id, new.filename, new.ocr_text);
        END;
        CREATE TRIGGER IF NOT EXISTS screenshots_ad AFTER DELETE ON screenshots BEGIN
            INSERT INTO screenshots_fts(screenshots_fts, rowid, filename, ocr_text)
            VALUES('delete', old.id, old.filename, old.ocr_text);
        END;
        CREATE TRIGGER IF NOT EXISTS screenshots_au AFTER UPDATE ON screenshots BEGIN
            INSERT INTO screenshots_fts(screenshots_fts, rowid, filename, ocr_text)
            VALUES('delete', old.id, old.filename, old.ocr_text);
            INSERT INTO screenshots_fts(rowid, filename, ocr_text)
            VALUES (new.id, new.filename, new.ocr_text);
        END;
        """)
    }

    deinit {
        sqlite3_close(db)
    }

    func upsert(_ item: IndexedScreenshot) throws {
        try queue.sync {
            let sql = """
            INSERT INTO screenshots(path, filename, created_at, updated_at, width, height, file_size, ocr_text)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ON CONFLICT(path) DO UPDATE SET
                filename = excluded.filename,
                updated_at = excluded.updated_at,
                width = excluded.width,
                height = excluded.height,
                file_size = excluded.file_size,
                ocr_text = excluded.ocr_text;
            """
            var statement: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
                throw SQLiteError.prepare(message: lastErrorMessage)
            }
            defer { sqlite3_finalize(statement) }

            bindText(statement, 1, item.path)
            bindText(statement, 2, item.filename)
            sqlite3_bind_double(statement, 3, item.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(statement, 4, item.updatedAt.timeIntervalSince1970)
            sqlite3_bind_int(statement, 5, Int32(item.width))
            sqlite3_bind_int(statement, 6, Int32(item.height))
            sqlite3_bind_int64(statement, 7, Int64(item.fileSize))
            bindText(statement, 8, item.ocrText)

            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw SQLiteError.step(message: lastErrorMessage)
            }
        }
    }

    func search(_ query: String, limit: Int = 80) throws -> [ScreenshotItem] {
        try queue.sync {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                return try fetchRecent(limit: limit)
            }
            return try fetchMatching(query: trimmed, limit: limit)
        }
    }

    func removeMissingFiles() throws {
        try queue.sync {
            let items = try fetchRecent(limit: 10_000)
            for item in items where !FileManager.default.fileExists(atPath: item.path) {
                try delete(path: item.path)
            }
        }
    }

    private func fetchRecent(limit: Int) throws -> [ScreenshotItem] {
        var statement: OpaquePointer?
        let sql = """
        SELECT id, path, filename, created_at, updated_at, width, height, ocr_text
        FROM screenshots
        ORDER BY created_at DESC
        LIMIT ?;
        """
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteError.prepare(message: lastErrorMessage)
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int(statement, 1, Int32(limit))
        return try collectItems(statement)
    }

    private func fetchMatching(query: String, limit: Int) throws -> [ScreenshotItem] {
        var statement: OpaquePointer?
        let sql = """
        SELECT s.id, s.path, s.filename, s.created_at, s.updated_at, s.width, s.height, s.ocr_text
        FROM screenshots_fts
        JOIN screenshots s ON s.id = screenshots_fts.rowid
        WHERE screenshots_fts MATCH ?
        ORDER BY rank
        LIMIT ?;
        """
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteError.prepare(message: lastErrorMessage)
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, ftsQuery(from: query))
        sqlite3_bind_int(statement, 2, Int32(limit))
        return try collectItems(statement)
    }

    private func delete(path: String) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, "DELETE FROM screenshots WHERE path = ?;", -1, &statement, nil) == SQLITE_OK else {
            throw SQLiteError.prepare(message: lastErrorMessage)
        }
        defer { sqlite3_finalize(statement) }
        bindText(statement, 1, path)
        guard sqlite3_step(statement) == SQLITE_DONE else {
            throw SQLiteError.step(message: lastErrorMessage)
        }
    }

    private func execute(_ sql: String) throws {
        try queue.sync {
            var error: UnsafeMutablePointer<CChar>?
            guard sqlite3_exec(db, sql, nil, nil, &error) == SQLITE_OK else {
                let message = error.map { String(cString: $0) } ?? lastErrorMessage
                sqlite3_free(error)
                throw SQLiteError.execute(message: message)
            }
        }
    }

    private func collectItems(_ statement: OpaquePointer?) throws -> [ScreenshotItem] {
        var results: [ScreenshotItem] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            results.append(ScreenshotItem(
                id: sqlite3_column_int64(statement, 0),
                path: columnText(statement, 1),
                filename: columnText(statement, 2),
                createdAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 3)),
                updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(statement, 4)),
                width: Int(sqlite3_column_int(statement, 5)),
                height: Int(sqlite3_column_int(statement, 6)),
                ocrText: columnText(statement, 7)
            ))
        }
        return results
    }

    private func ftsQuery(from query: String) -> String {
        query
            .split(whereSeparator: { $0.isWhitespace })
            .map { token in
                token.filter { $0.isLetter || $0.isNumber || $0 == "_" }
            }
            .filter { !$0.isEmpty }
            .map { "\($0)*" }
            .joined(separator: " ")
    }

    private func bindText(_ statement: OpaquePointer?, _ index: Int32, _ value: String) {
        sqlite3_bind_text(statement, index, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }

    private func columnText(_ statement: OpaquePointer?, _ index: Int32) -> String {
        guard let text = sqlite3_column_text(statement, index) else {
            return ""
        }
        return String(cString: text)
    }

    private var lastErrorMessage: String {
        guard let db, let message = sqlite3_errmsg(db) else {
            return "Unknown SQLite error"
        }
        return String(cString: message)
    }
}

extension SQLiteIndex: @unchecked Sendable {}

struct IndexedScreenshot {
    let path: String
    let filename: String
    let createdAt: Date
    let updatedAt: Date
    let width: Int
    let height: Int
    let fileSize: UInt64
    let ocrText: String
}

enum SQLiteError: Error, LocalizedError {
    case open(message: String)
    case prepare(message: String)
    case step(message: String)
    case execute(message: String)

    var errorDescription: String? {
        switch self {
        case .open(let message), .prepare(let message), .step(let message), .execute(let message):
            return message
        }
    }
}
