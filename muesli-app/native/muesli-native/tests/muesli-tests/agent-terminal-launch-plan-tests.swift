// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal Launch Plan Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Agent terminal launch plan")
struct AgentTerminalLaunchPlanTests {
    private let appFolder = "/Applications/Muesli.app/Contents/MacOS"

    private func makeFolder(named name: String = "agent-folder") throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("agent-terminal-plan-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    private func config(folder: String) -> AppConfig {
        var config = AppConfig()
        config.agentTerminalFolder = folder
        return config
    }

    @Test("A folder that exists gives a login shell there with the app folder first on PATH")
    func loginShellInFolder() throws {
        let folder = try makeFolder()
        defer { remove(folder) }

        let plan = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path),
            environment: ["SHELL": "/bin/bash", "PATH": "/usr/local/bin:/usr/bin", "HOME": "/home/operator"],
            appExecutableFolder: appFolder)

        #expect(plan.executable == "/bin/bash")
        #expect(plan.arguments == ["-l", "-i"])
        #expect(plan.workingDirectory == folder.path)
        #expect(plan.environment["PATH"] == "\(appFolder):/usr/local/bin:/usr/bin")
        #expect(plan.environment["PATH"]?.split(separator: ":").first.map(String.init) == appFolder)
        #expect(plan.environment["HOME"] == "/home/operator")
    }

    @Test("A missing or unusable SHELL falls back to zsh and a missing PATH to the system folders")
    func fallbacks() throws {
        let folder = try makeFolder()
        defer { remove(folder) }

        let unset = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path), environment: [:], appExecutableFolder: appFolder)
        #expect(unset.executable == "/bin/zsh")
        #expect(unset.environment["PATH"] == "\(appFolder):/usr/bin:/bin:/usr/sbin:/sbin")

        let broken = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path),
            environment: ["SHELL": "/nonexistent/shell"], appExecutableFolder: appFolder)
        #expect(broken.executable == "/bin/zsh")
    }

    @Test("A folder that does not exist throws an error that names it")
    func missingFolderNamesIt() throws {
        let folder = try makeFolder()
        remove(folder)
        let error = #expect(throws: AgentTerminalLaunchPlan.Failure.self) {
            try AgentTerminalLaunchPlan.make(
                config: config(folder: folder.path), environment: [:], appExecutableFolder: appFolder)
        }
        #expect(error == .missingFolder(folder.path))
        #expect(error?.errorDescription?.contains(folder.path) == true)
    }

    @Test("A file where the folder should be and an empty setting both start nothing")
    func notAFolderAndEmptySetting() throws {
        let folder = try makeFolder()
        defer { remove(folder) }
        let file = folder.appendingPathComponent("plain-file")
        try Data().write(to: file)

        #expect(throws: AgentTerminalLaunchPlan.Failure.missingFolder(file.path)) {
            try AgentTerminalLaunchPlan.make(
                config: config(folder: file.path), environment: [:], appExecutableFolder: appFolder)
        }
        #expect(throws: AgentTerminalLaunchPlan.Failure.folderNotChosen) {
            try AgentTerminalLaunchPlan.make(
                config: config(folder: "  "), environment: [:], appExecutableFolder: appFolder)
        }
    }

    @Test("A folder with spaces and non-ASCII characters is the working directory as written")
    func unusualFolderName() throws {
        let folder = try makeFolder(named: "Agent map é ü 会議")
        defer { remove(folder) }

        let plan = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path), environment: [:], appExecutableFolder: appFolder)
        #expect(plan.workingDirectory == folder.path)
    }

    @Test("No argument and no environment value carries meeting text")
    func noMeetingText() throws {
        let folder = try makeFolder()
        defer { remove(folder) }
        let fixture = "Alex said the Q3 budget for Project Heron is 48,000 euros"

        var fixtureConfig = config(folder: folder.path)
        fixtureConfig.userName = fixture
        fixtureConfig.meetingSummaryOutputLanguage = fixture
        fixtureConfig.customWords = [CustomWord(word: fixture, replacement: fixture)]
        let base = ["SHELL": "/bin/bash", "PATH": "/usr/bin", "LANG": "en_US.UTF-8"]

        let plan = try AgentTerminalLaunchPlan.make(
            config: fixtureConfig, environment: base, appExecutableFolder: appFolder)

        var everyValue = plan.arguments + [plan.executable, plan.workingDirectory]
        everyValue += plan.environment.map { "\($0.key)=\($0.value)" }
        #expect(everyValue.allSatisfy { !$0.contains("Heron") && !$0.contains("Alex") })
        #expect(plan.environment.filter { $0.key != "PATH" } == base.filter { $0.key != "PATH" })
    }

    @Test("The child environment names the terminal, keeps the rest and defaults LANG to UTF-8")
    func childEnvironment() throws {
        let folder = try makeFolder()
        defer { remove(folder) }

        let inherited = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path),
            environment: ["TERM": "dumb", "LANG": "nl_NL.UTF-8", "HOME": "/home/operator", "PATH": "/usr/bin"],
            appExecutableFolder: appFolder)
        let values = Dictionary(uniqueKeysWithValues: inherited.childEnvironment.map { entry -> (String, String) in
            let split = entry.split(separator: "=", maxSplits: 1).map(String.init)
            return (split[0], split[1])
        })
        #expect(values["TERM"] == "xterm-256color")
        #expect(values["COLORTERM"] == "truecolor")
        #expect(values["LANG"] == "nl_NL.UTF-8")
        #expect(values["HOME"] == "/home/operator")
        #expect(values["PATH"] == "\(appFolder):/usr/bin")

        let bare = try AgentTerminalLaunchPlan.make(
            config: config(folder: folder.path), environment: [:], appExecutableFolder: appFolder)
        #expect(bare.childEnvironment.contains("LANG=en_US.UTF-8"))
    }

    @Test("The folder setting is empty by default and reads from the config file")
    func folderSettingRoundTrip() throws {
        let defaults = AppConfig()
        #expect(defaults.agentTerminalFolder.isEmpty)
        #expect(defaults.agentTerminalSkillFolder.isEmpty)

        let json = Data(#"{"agent_terminal_folder": "/work/agents", "agent_terminal_skill_folder": "/work/skill"}"#.utf8)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: json)
        #expect(decoded.agentTerminalFolder == "/work/agents")
        #expect(decoded.agentTerminalSkillFolder == "/work/skill")

        let again = try JSONDecoder().decode(AppConfig.self, from: JSONEncoder().encode(decoded))
        #expect(again.agentTerminalFolder == "/work/agents")
        #expect(again.agentTerminalSkillFolder == "/work/skill")
    }
}
