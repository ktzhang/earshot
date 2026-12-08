import SQLite3
import XCTest
@testable import Earshot

/// The import's reading half, against a database laid out the way Wispr
/// Flow's is: its `Dictionary` table, with the columns the import reads.
final class WisprFlowDictionaryTests: EarshotTestCase {
    private func makeDatabase(_ rows: [(phrase: String, replacement: String?, deleted: Bool)]) throws -> URL {
        let url = tempDirectory.appendingPathComponent("flow.sqlite")
        var connection: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &connection), SQLITE_OK)
        defer { sqlite3_close(connection) }

        var sql = "CREATE TABLE Dictionary (id TEXT, phrase TEXT, replacement TEXT, isDeleted INTEGER, isSnippet INTEGER, createdAt TEXT);"
        for (index, row) in rows.enumerated() {
            let replacement = row.replacement.map { "'\($0)'" } ?? "NULL"
            sql += "INSERT INTO Dictionary VALUES ('\(index)', '\(row.phrase)', \(replacement), \(row.deleted ? 1 : 0), 0, '2026-12-0\(index + 1)');"
        }
        XCTAssertEqual(sqlite3_exec(connection, sql, nil, nil, nil), SQLITE_OK)
        return url
    }

    func testReadsEveryEntryThatIsNotDeletedOldestFirst() throws {
        let database = try makeDatabase([
            ("Kevin Zhang", nil, false),
            ("btw", "by the way", false),
            ("gone", "deleted", true),
            ("my email address", "me@example.com", false),
        ])

        let entries = try WisprFlowDictionary.entries(in: database)

        XCTAssertEqual(entries.map(\.phrase), ["Kevin Zhang", "btw", "my email address"])
        XCTAssertEqual(entries.map(\.replacement), ["", "by the way", "me@example.com"])
    }

    func testAMissingDatabaseIsAnErrorNotAnEmptyList() {
        let nowhere = tempDirectory.appendingPathComponent("absent/flow.sqlite")

        XCTAssertThrowsError(try WisprFlowDictionary.entries(in: nowhere))
    }
}
