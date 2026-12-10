// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal Launch Plan
// ───────────────────────────────────────────────────────────────
import Foundation

/// Everything the Agent terminal needs to start a shell, decided before any process exists.
/// It holds the folder, the shell and the environment, and nothing from a meeting: an agent
/// asks `muesli-cli` for what it needs, so the operator sees what it reads.
struct AgentTerminalLaunchPlan: Equatable {
    enum Failure: Error, Equatable, LocalizedError {
        case folderNotChosen
        case missingFolder(String)

        var errorDescription: String? {
            switch self {
            case .folderNotChosen:
                "Choose the agent folder first."
            case .missingFolder(let path):
                "The agent folder \(path) does not exist. Prepare it again or choose another folder."
            }
        }
    }

    static let fallbackShell = "/bin/zsh"
    static let fallbackPath = "/usr/bin:/bin:/usr/sbin:/sbin"

    let executable: String
    let arguments: [String]
    let workingDirectory: String
    let environment: [String: String]

    /// KEY=VALUE pairs for the child process. TERM and COLORTERM tell the programs inside which terminal
    /// they draw on, so they replace anything inherited. LANG falls back to UTF-8 because an app opened
    /// from Finder has none and the agents print Unicode.
    var childEnvironment: [String] {
        var merged = environment
        merged["TERM"] = "xterm-256color"
        merged["COLORTERM"] = "truecolor"
        if merged["LANG"] == nil { merged["LANG"] = "en_US.UTF-8" }
        return merged.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
    }

    /// The folder holding the app's own executables, where `muesli-cli` sits.
    static var appExecutableFolder: String {
        Bundle.main.executableURL?.deletingLastPathComponent().path ?? ""
    }

    /// A login shell reads the operator's profile, so `claude`, `opencode` and `pi` resolve
    /// even when the app was opened from Finder with a bare environment. The app folder goes
    /// first on `PATH` so `muesli-cli` resolves to the copy that belongs to this app.
    static func make(
        config: AppConfig,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        appExecutableFolder: String = AgentTerminalLaunchPlan.appExecutableFolder,
        fileManager: FileManager = .default
    ) throws -> AgentTerminalLaunchPlan {
        let folder = config.agentTerminalFolder
        guard !folder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Failure.folderNotChosen
        }
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw Failure.missingFolder(folder)
        }

        var shell = fallbackShell
        if let configured = environment["SHELL"], fileManager.isExecutableFile(atPath: configured) {
            shell = configured
        }
        var launchEnvironment = environment
        launchEnvironment["PATH"] = appExecutableFolder + ":" + (environment["PATH"] ?? fallbackPath)
        return AgentTerminalLaunchPlan(
            executable: shell, arguments: ["-l", "-i"],
            workingDirectory: folder, environment: launchEnvironment)
    }
}
