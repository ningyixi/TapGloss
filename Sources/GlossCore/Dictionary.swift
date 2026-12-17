import Foundation
import SQLite3

public struct Gloss: Equatable, Sendable {
    public let headword: String
    public let meaning: String

    public init(headword: String, meaning: String) {
        self.headword = headword
        self.meaning = meaning
    }
}

/// One read-only connection with a reusable statement. Use from a single caller.
public final class OfflineDictionary {
    private let database: OpaquePointer
    private let query: OpaquePointer

    public init(url: URL) throws {
        var handle: OpaquePointer?
        let result = sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil)
        guard result == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw CocoaError(.fileReadUnknown)
        }
        var statement: OpaquePointer?
        let sql = "SELECT headword, meaning FROM words WHERE token = ?"
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            sqlite3_close(handle)
            throw CocoaError(.fileReadCorruptFile)
        }
        database = handle
        query = statement
    }

    deinit {
        sqlite3_finalize(query)
        sqlite3_close(database)
    }

    public func lookup(_ word: String) -> Gloss? {
        let token = word.replacingOccurrences(of: "’", with: "'")
        let folded = token.lowercased()
        // Exact spelling wins for pairs like "US" and "us".
        if token != folded, let match = fetch(token) { return match }
        if let match = fetch(folded) { return match }
        if folded.hasSuffix("'s"), token.count > 2 {
            let stem = String(token.dropLast(2))
            return fetch(stem) ?? fetch(stem.lowercased())
        }
        return nil
    }

    private func fetch(_ token: String) -> Gloss? {
        token.withCString { text in
            // The binding lives only inside withCString, so SQLite can borrow the bytes.
            defer {
                sqlite3_reset(query)
                sqlite3_clear_bindings(query)
            }
            guard sqlite3_bind_text(query, 1, text, -1, nil) == SQLITE_OK,
                  sqlite3_step(query) == SQLITE_ROW,
                  let headword = sqlite3_column_text(query, 0),
                  let meaning = sqlite3_column_text(query, 1) else { return nil }
            return Gloss(headword: String(cString: headword), meaning: String(cString: meaning))
        }
    }
}
