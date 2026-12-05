import Foundation
import SQLite3
import Testing
import MuesliCore
@testable import MuesliCLI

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

        let sql = """
            EXPLAIN QUERY PLAN
            SELECT id FROM meetings
            WHERE folder_id = 1 AND deleted_at IS NULL
            ORDER BY julianday(start_time) DESC, id DESC
            LIMIT 10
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
    }
}
