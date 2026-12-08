import Foundation
import SQLite3

/// Wispr Flow's dictionary, read so its entries can be brought into Earshot's.
///
/// Opened read-only and `immutable`: Wispr Flow may be running, and it keeps
/// the database in WAL mode, where even a read-only open writes the shared
/// memory file and takes locks. Immutable does neither — at the cost of not
/// seeing a change Wispr Flow has yet to checkpoint into the file, which the
/// next import picks up.
enum WisprFlowDictionary {
    enum ReadError: LocalizedError {
        case unreadable(String)

        var errorDescription: String? {
            switch self {
            case .unreadable(let reason): return "Wispr Flow's dictionary could not be read: \(reason)"
            }
        }
    }

    static var databaseURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Wispr Flow/flow.sqlite")
    }

    /// Whether there is a Wispr Flow to import from — what decides whether the
    /// pane offers the button at all.
    static var isAvailable: Bool {
        FileManager.default.fileExists(atPath: databaseURL.path)
    }

    /// Every entry it holds that has not been deleted, oldest first.
    static func entries(in database: URL = databaseURL) throws -> [DictionaryEntry] {
        var connection: OpaquePointer?
        let uri = database.absoluteString + "?immutable=1"
        guard sqlite3_open_v2(uri, &connection, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else {
            let reason = connection.map { String(cString: sqlite3_errmsg($0)) } ?? "it would not open"
            sqlite3_close(connection)
            throw ReadError.unreadable(reason)
        }
        defer { sqlite3_close(connection) }

        let query = "SELECT phrase, replacement FROM Dictionary WHERE COALESCE(isDeleted, 0) = 0 ORDER BY createdAt"
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(connection, query, -1, &statement, nil) == SQLITE_OK else {
            throw ReadError.unreadable(String(cString: sqlite3_errmsg(connection)))
        }
        defer { sqlite3_finalize(statement) }

        var entries: [DictionaryEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let phrase = sqlite3_column_text(statement, 0).map { String(cString: $0) } ?? ""
            let replacement = sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? ""
            guard !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            entries.append(DictionaryEntry(phrase: phrase, replacement: replacement))
        }
        return entries
    }
}
