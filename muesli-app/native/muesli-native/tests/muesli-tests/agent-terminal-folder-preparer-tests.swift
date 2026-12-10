// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal Folder Preparer Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Agent terminal folder preparer")
struct AgentTerminalFolderPreparerTests {
    private let fileManager = FileManager.default
    private let linkPaths = [".claude/skills/sk-muesli-meetings", ".opencode/skills/sk-muesli-meetings", ".pi/skills/sk-muesli-meetings"]

    /// A scratch area holding a skill folder with a `SKILL.md` and the path of a folder that does not exist yet.
    private struct Scratch {
        let root: URL
        var skill: URL { root.appendingPathComponent("skill", isDirectory: true) }
        var agent: URL { root.appendingPathComponent("agent folder é", isDirectory: true) }
    }

    private func makeScratch() throws -> Scratch {
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("agent-terminal-preparer-\(UUID().uuidString)", isDirectory: true)
        let scratch = Scratch(root: root)
        try fileManager.createDirectory(at: scratch.skill, withIntermediateDirectories: true)
        try Data("name: sk-muesli-meetings\n".utf8).write(to: scratch.skill.appendingPathComponent("SKILL.md"))
        return scratch
    }

    private func prepare(_ scratch: Scratch) throws -> AgentTerminalFolderPreparer.Result {
        try AgentTerminalFolderPreparer.prepare(folder: scratch.agent.path, skillFolder: scratch.skill.path)
    }

    private func modified(_ url: URL) throws -> Date {
        try #require(fileManager.attributesOfItem(atPath: url.path)[.modificationDate] as? Date)
    }

    @Test("A first run creates the folder, both guide files and three skill links")
    func firstRun() throws {
        let scratch = try makeScratch()
        defer { try? fileManager.removeItem(at: scratch.root) }

        let result = try prepare(scratch)

        #expect(result.changed)
        let agents = try String(contentsOf: scratch.agent.appendingPathComponent("AGENTS.md"), encoding: .utf8)
        #expect(agents.contains("meeting-notes/"))
        #expect(agents.contains("local-settings.json"))
        #expect(agents.contains("config.json"))
        #expect(try String(contentsOf: scratch.agent.appendingPathComponent("CLAUDE.md"), encoding: .utf8) == "@AGENTS.md\n")
        for link in linkPaths {
            let destination = try fileManager.destinationOfSymbolicLink(atPath: scratch.agent.appendingPathComponent(link).path)
            #expect(destination == scratch.skill.path)
        }
    }

    @Test("A second run changes nothing the first run made")
    func secondRunChangesNothing() throws {
        let scratch = try makeScratch()
        defer { try? fileManager.removeItem(at: scratch.root) }
        _ = try prepare(scratch)
        let watched = ["AGENTS.md", "CLAUDE.md"] + linkPaths
        let before = try watched.map { try modified(scratch.agent.appendingPathComponent($0)) }

        Thread.sleep(forTimeInterval: 1.1)
        let result = try prepare(scratch)

        #expect(!result.changed)
        let after = try watched.map { try modified(scratch.agent.appendingPathComponent($0)) }
        #expect(before == after)
    }

    @Test("An AGENTS.md, a CLAUDE.md and a skill folder the operator made are kept")
    func keepsOperatorFiles() throws {
        let scratch = try makeScratch()
        defer { try? fileManager.removeItem(at: scratch.root) }
        try fileManager.createDirectory(at: scratch.agent.appendingPathComponent(".pi/skills/sk-muesli-meetings"), withIntermediateDirectories: true)
        try Data("own notes".utf8).write(to: scratch.agent.appendingPathComponent(".pi/skills/sk-muesli-meetings/mine.txt"))
        try Data("my rules\n".utf8).write(to: scratch.agent.appendingPathComponent("AGENTS.md"))
        try Data("@my-rules.md\n".utf8).write(to: scratch.agent.appendingPathComponent("CLAUDE.md"))

        _ = try prepare(scratch)

        #expect(try String(contentsOf: scratch.agent.appendingPathComponent("AGENTS.md"), encoding: .utf8) == "my rules\n")
        #expect(try String(contentsOf: scratch.agent.appendingPathComponent("CLAUDE.md"), encoding: .utf8) == "@my-rules.md\n")
        #expect(fileManager.fileExists(atPath: scratch.agent.appendingPathComponent(".pi/skills/sk-muesli-meetings/mine.txt").path))
        #expect((try? fileManager.destinationOfSymbolicLink(atPath: scratch.agent.appendingPathComponent(".pi/skills/sk-muesli-meetings").path)) == nil)
        #expect(try fileManager.destinationOfSymbolicLink(atPath: scratch.agent.appendingPathComponent(".claude/skills/sk-muesli-meetings").path) == scratch.skill.path)
    }

    @Test("A link that points at an old skill folder is pointed at the current one")
    func relinksStaleLink() throws {
        let scratch = try makeScratch()
        defer { try? fileManager.removeItem(at: scratch.root) }
        let stale = scratch.agent.appendingPathComponent(".claude/skills/sk-muesli-meetings")
        try fileManager.createDirectory(at: stale.deletingLastPathComponent(), withIntermediateDirectories: true)
        try fileManager.createSymbolicLink(atPath: stale.path, withDestinationPath: scratch.root.appendingPathComponent("old-skill").path)

        let result = try prepare(scratch)

        #expect(result.changed)
        #expect(try fileManager.destinationOfSymbolicLink(atPath: stale.path) == scratch.skill.path)
    }

    @Test("A folder that cannot hold the setup is refused before anything is written")
    func refusals() throws {
        let scratch = try makeScratch()
        defer { try? fileManager.removeItem(at: scratch.root) }

        let noSkill = scratch.root.appendingPathComponent("no-skill", isDirectory: true)
        try fileManager.createDirectory(at: noSkill, withIntermediateDirectories: true)
        #expect(throws: AgentTerminalFolderPreparer.Failure.skillNotFound(noSkill.path)) {
            try AgentTerminalFolderPreparer.prepare(folder: scratch.agent.path, skillFolder: noSkill.path)
        }

        let inside = scratch.skill.appendingPathComponent("agents").path
        #expect(throws: AgentTerminalFolderPreparer.Failure.folderInsideSkill(inside)) {
            try AgentTerminalFolderPreparer.prepare(folder: inside, skillFolder: scratch.skill.path)
        }
        #expect(!fileManager.fileExists(atPath: scratch.agent.path))
        #expect(!fileManager.fileExists(atPath: inside))

        let plainFile = scratch.root.appendingPathComponent("plain-file")
        try Data().write(to: plainFile)
        #expect(throws: AgentTerminalFolderPreparer.Failure.notAFolder(plainFile.path)) {
            try AgentTerminalFolderPreparer.prepare(folder: plainFile.path, skillFolder: scratch.skill.path)
        }

        // A runtime folder that is a link would send the skill link outside the agent folder.
        let outside = scratch.root.appendingPathComponent("outside", isDirectory: true)
        try fileManager.createDirectory(at: outside, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: scratch.agent, withIntermediateDirectories: true)
        try fileManager.createSymbolicLink(atPath: scratch.agent.appendingPathComponent(".claude").path, withDestinationPath: outside.path)
        let linked = scratch.agent.appendingPathComponent(".claude").path
        #expect(throws: AgentTerminalFolderPreparer.Failure.linkedOutside(linked)) {
            try prepare(scratch)
        }
        #expect(try fileManager.contentsOfDirectory(atPath: outside.path).isEmpty)
        #expect(!fileManager.fileExists(atPath: scratch.agent.appendingPathComponent("AGENTS.md").path))
    }
}
