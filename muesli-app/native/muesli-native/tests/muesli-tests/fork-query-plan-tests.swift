// ───────────────────────────────────────────────────────────────
// MODULE: Fork Query Plan Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
import MuesliCore
@testable import MuesliCLI

// The two folder list clauses live here so the plan query and the source check read the same text.
private let folderListWhere = "WHERE folder_id = f.id AND deleted_at IS NULL"
private let folderListOrderBy = "ORDER BY julianday(start_time) DESC, id DESC"

@Suite("Fork query plan")
struct ForkQueryPlanTests {
    // The SQL mirrors the folder list query of DictationStore.recentMeetings. This test guards
    // the chronological index that a repin could drop.
    @Test("The folder meeting list reads through the chronological index")
    func folderListUsesChronologicalIndex() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("fork-query-plan-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let databaseURL = folder.appendingPathComponent("muesli.db")
        try CLIContext(dbPath: databaseURL.path, supportDir: nil).store.migrateIfNeeded()

        var db: OpaquePointer?
        #expect(sqlite3_open(databaseURL.path, &db) == SQLITE_OK)
        defer { sqlite3_close(db) }

        // The plan query mirrors the store's correlated subquery, so one folder row joins the
        // meetings read that carries the clause text the store ships.
        let sql = """
            EXPLAIN QUERY PLAN
            WITH f(id) AS (SELECT 1)
            SELECT candidate.id FROM f
            JOIN meetings candidate ON candidate.id IN (
                SELECT id FROM meetings
                \(folderListWhere)
                \(folderListOrderBy)
                LIMIT 10
            )
            """

        var statement: OpaquePointer?
        #expect(sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK)

        var plan = ""
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let detail = sqlite3_column_text(statement, 3) else { continue }
            plan += String(cString: detail) + "\n"
        }
        sqlite3_finalize(statement)

        #expect(plan.contains("idx_meetings_folder_chronological"), "query plan: \(plan)")

        // The plan text alone would still pass if a repin rewrote the clauses, and the store
        // holds the ORDER BY text three times, so anchor the search on the WHERE line.
        let storeDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("sources/muesli-core", isDirectory: true)
        let storeURL = storeDirectory
            .appendingPathComponent(["dictation-store", "swift"].joined(separator: "."))
        guard let source = try? String(contentsOf: storeURL, encoding: .utf8) else {
            Issue.record("Could not read the store source at \(storeURL.path)")
            return
        }
        let lines = source.components(separatedBy: "\n")
        let whereLines = lines.indices.filter { index in
            lines[index].contains(folderListWhere) && lines[index].contains("folder_id = f.id")
        }
        guard whereLines.count == 1, let whereLine = whereLines.first else {
            Issue.record("Expected one store line with the folder list WHERE clause, found \(whereLines.count)")
            return
        }
        guard lines.indices.contains(whereLine + 1) else {
            Issue.record("The folder list WHERE line has no following line")
            return
        }
        let orderByLine = lines[whereLine + 1].trimmingCharacters(in: .whitespaces)
        #expect(orderByLine == folderListOrderBy, "store ORDER BY line: \(orderByLine)")
    }
}
