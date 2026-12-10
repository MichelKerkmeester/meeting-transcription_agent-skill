// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal Folder Preparer
// ───────────────────────────────────────────────────────────────
import Foundation

/// Sets up the folder an agent starts in, so `claude`, `opencode` and `pi` each find the
/// Muesli skill there. The skill is linked and not copied, because its scripts find their
/// library from their own path. Running it again changes nothing it already made, and a file
/// the operator wrote is never replaced.
enum AgentTerminalFolderPreparer {
    enum Failure: Error, Equatable, LocalizedError {
        case skillNotFound(String)
        case folderInsideSkill(String)
        case notAFolder(String)
        case linkedOutside(String)

        var errorDescription: String? {
            switch self {
            case .skillNotFound(let path):
                "The skill folder \(path) holds no SKILL.md. Choose the folder of the Muesli skill."
            case .folderInsideSkill(let path):
                "The agent folder \(path) lies inside the skill folder. Choose a folder outside it."
            case .notAFolder(let path):
                "\(path) is a file, not a folder."
            case .linkedOutside(let path):
                "\(path) is a link, so the setup would write outside the agent folder. Remove the link or choose another folder."
            }
        }
    }

    struct Result: Equatable {
        /// What this run created or replaced, in order. Empty when the folder was already set up.
        let changes: [String]
        var changed: Bool { !changes.isEmpty }
    }

    static let skillName = "sk-muesli-meetings"
    static let runtimeFolders = [".claude", ".opencode", ".pi"]

    static let agentsGuide = """
    # Muesli agent folder

    This folder is where the Muesli app starts claude, opencode and pi.

    - The Muesli skill is linked into `.claude/skills/`, `.opencode/skills/` and `.pi/skills/` as `sk-muesli-meetings`.
    - Do not read, list or open `meeting-notes/`, `local-settings.json` or `config.json` under that skill, and do not read anything under `~/Library/Application Support/Muesli`.
    - Ask the Muesli library for what a task needs through `muesli-cli`, and read only that.

    """

    static func prepare(folder: String, skillFolder: String, fileManager: FileManager = .default) throws -> Result {
        let skill = URL(fileURLWithPath: skillFolder).standardizedFileURL
        let agent = URL(fileURLWithPath: folder).standardizedFileURL
        guard fileManager.fileExists(atPath: skill.appendingPathComponent("SKILL.md").path) else {
            throw Failure.skillNotFound(skillFolder)
        }
        guard !isInside(agent, of: skill) else { throw Failure.folderInsideSkill(folder) }
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: agent.path, isDirectory: &isDirectory), !isDirectory.boolValue {
            throw Failure.notAFolder(folder)
        }
        // Every check comes before the first write, so a refusal leaves the folder as it was.
        for runtime in runtimeFolders {
            for part in [runtime, runtime + "/skills"] {
                let url = agent.appendingPathComponent(part)
                if isLink(url, fileManager) { throw Failure.linkedOutside(url.path) }
            }
        }

        var changes: [String] = []
        if !exists(agent, fileManager) {
            try fileManager.createDirectory(at: agent, withIntermediateDirectories: true)
            changes.append("created the folder")
        }
        for (name, text) in [("AGENTS.md", agentsGuide), ("CLAUDE.md", "@AGENTS.md\n")] {
            if try writeIfAbsent(text, to: agent.appendingPathComponent(name), fileManager) {
                changes.append("wrote \(name)")
            }
        }
        for runtime in runtimeFolders {
            let skills = agent.appendingPathComponent(runtime).appendingPathComponent("skills", isDirectory: true)
            try fileManager.createDirectory(at: skills, withIntermediateDirectories: true)
            if let change = try link(skills.appendingPathComponent(skillName), to: skill, fileManager) {
                changes.append("\(change) \(runtime)/skills/\(skillName)")
            }
        }
        return Result(changes: changes)
    }

    private static func exists(_ url: URL, _ fileManager: FileManager) -> Bool {
        (try? fileManager.attributesOfItem(atPath: url.path)) != nil
    }

    private static func isLink(_ url: URL, _ fileManager: FileManager) -> Bool {
        let type = (try? fileManager.attributesOfItem(atPath: url.path))?[.type] as? FileAttributeType
        return type == .typeSymbolicLink
    }

    /// Compares the paths as written and with their links resolved, because a folder that
    /// does not exist yet cannot be resolved and a temporary path may be a link itself.
    private static func isInside(_ folder: URL, of skill: URL) -> Bool {
        func within(_ inner: String, _ outer: String) -> Bool { inner == outer || inner.hasPrefix(outer + "/") }
        return within(folder.path, skill.path)
            || within(folder.resolvingSymlinksInPath().path, skill.resolvingSymlinksInPath().path)
    }

    /// Writes a file that does not exist yet. An existing entry, even a broken link, is kept.
    private static func writeIfAbsent(_ text: String, to url: URL, _ fileManager: FileManager) throws -> Bool {
        guard !exists(url, fileManager) else { return false }
        try Data(text.utf8).write(to: url, options: .withoutOverwriting)
        return true
    }

    /// Returns "linked" or "relinked" when it wrote the link, and nil when the link was right
    /// already or the entry is something the operator made.
    private static func link(_ url: URL, to skill: URL, _ fileManager: FileManager) throws -> String? {
        guard exists(url, fileManager) else {
            try fileManager.createSymbolicLink(at: url, withDestinationURL: skill)
            return "linked"
        }
        guard isLink(url, fileManager) else { return nil }
        if try fileManager.destinationOfSymbolicLink(atPath: url.path) == skill.path { return nil }
        try fileManager.removeItem(at: url)
        try fileManager.createSymbolicLink(at: url, withDestinationURL: skill)
        return "relinked"
    }
}
