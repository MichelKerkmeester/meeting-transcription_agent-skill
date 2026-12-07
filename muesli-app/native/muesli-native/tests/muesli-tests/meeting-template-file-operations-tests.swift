// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Template File Operations Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import os
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

@MainActor
private final class MessageBox {
    var text: String?
}

@MainActor
@Suite("Meeting template file operations")
struct MeetingTemplateFileOperationsTests {
    private func fixture() throws -> (MuesliController, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let database = DictationStore(databaseURL: root.appendingPathComponent("test.db"))
        try database.migrateIfNeeded()
        let config = makeTestConfigStore(supportDirectory: root)
        config.save(AppConfig())
        return (MuesliController(runtime: .init(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
                                dictationStore: database, configStore: config), root)
    }

    private func makeTemplate(_ name: String, prompt: String) -> CustomMeetingTemplate {
        CustomMeetingTemplate(
            id: UUID().uuidString,
            name: name,
            prompt: prompt,
            icon: "square.and.pencil"
        )
    }

    @Test("Import reports added, updated and skipped counts")
    func importTemplatesReportsCounts() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        controller.updateConfig {
            $0.customMeetingTemplates = [
                CustomMeetingTemplate(
                    id: "keep-me",
                    name: "Weekly",
                    prompt: "old",
                    icon: "square.and.pencil"
                ),
            ]
        }

        let url = root.appendingPathComponent("templates.json")
        try CustomMeetingTemplateCodec.encode([
            makeTemplate("Weekly", prompt: "new"),
            makeTemplate("Retro", prompt: "What went well"),
        ]).write(to: url)

        let box = MessageBox()
        let first = try #require(controller.importTemplates(from: url, completion: { box.text = $0 }))
        await first.value
        #expect(box.text == "Imported 1 new, updated 1, skipped 0 templates. Replaced the prompt or icon of: Weekly.")
        #expect(controller.config.customMeetingTemplates.count == 2)
        let weekly = try #require(controller.config.customMeetingTemplates.first { $0.id == "keep-me" })
        #expect(weekly.name == "Weekly")
        #expect(weekly.prompt == "new")

        box.text = nil
        let repeated = try #require(controller.importTemplates(from: url, completion: { box.text = $0 }))
        await repeated.value
        #expect(box.text == "All templates were already present.")
        #expect(controller.config.customMeetingTemplates.count == 2)

        let emptyURL = root.appendingPathComponent("empty.json")
        try Data("[]".utf8).write(to: emptyURL)
        box.text = nil
        let empty = try #require(controller.importTemplates(from: emptyURL, completion: { box.text = $0 }))
        await empty.value
        #expect(box.text == "The selected file did not contain any templates.")
    }

    @Test("Export writes a portable file")
    func exportTemplatesWritesFile() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        controller.updateConfig {
            $0.customMeetingTemplates = [
                makeTemplate("Weekly", prompt: "Review the week"),
                makeTemplate("Retro", prompt: "What went well"),
            ]
        }

        let box = MessageBox()
        let output = root.appendingPathComponent("out.json")
        let export = controller.exportTemplates(to: output, completion: { box.text = $0 })
        await export.value
        #expect(box.text == "Exported 2 templates.")

        let exported = try CustomMeetingTemplateCodec.decode(Data(contentsOf: output))
        #expect(exported.map(\.name) == ["Weekly", "Retro"])
        let raw = String(decoding: try Data(contentsOf: output), as: UTF8.self)
        #expect(!raw.contains("\"id\""))

        controller.updateConfig { $0.customMeetingTemplates = [] }
        let emptyOutput = root.appendingPathComponent("empty.json")
        box.text = nil
        let emptyExport = controller.exportTemplates(to: emptyOutput, completion: { box.text = $0 })
        await emptyExport.value
        #expect(box.text == "Exported 0 templates.")
        let parsed = try JSONSerialization.jsonObject(with: Data(contentsOf: emptyOutput)) as? [Any]
        #expect(parsed?.isEmpty == true)
    }

    @Test("Import rejects a wrong file and stores nothing")
    func importRejectsWrongFileAndStoresNothing() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let seeded = [
            CustomMeetingTemplate(
                id: "seed",
                name: "Weekly",
                prompt: "Review the week",
                icon: "square.and.pencil"
            ),
        ]
        controller.updateConfig { $0.customMeetingTemplates = seeded }

        let invalid = root.appendingPathComponent("invalid.json")
        try Data(#"{"foo":1}"#.utf8).write(to: invalid)
        let box = MessageBox()
        let rejected = try #require(controller.importTemplates(from: invalid, completion: { box.text = $0 }))
        await rejected.value
        let message = try #require(box.text)
        #expect(message.hasPrefix("Could not import the templates."))
        #expect(message.contains("The file is not a valid muesli template list."))
        #expect(controller.config.customMeetingTemplates == seeded)

        box.text = nil
        let missing = try #require(controller.importTemplates(
            from: root.appendingPathComponent("missing.json"),
            completion: { box.text = $0 }
        ))
        await missing.value
        #expect(box.text?.hasPrefix("Could not import the templates.") == true)
        #expect(controller.config.customMeetingTemplates == seeded)
    }

    @Test("Import of five hundred templates stores them all")
    func importFiveHundredTemplatesStoresAll() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let templates = (0..<500).map { index in
            CustomMeetingTemplate(
                id: "template-\(index)",
                name: "Template \(index)",
                prompt: "Body \(index)",
                icon: "square.and.pencil"
            )
        }
        let url = root.appendingPathComponent("bulk.json")
        try CustomMeetingTemplateCodec.encode(templates).write(to: url)

        let box = MessageBox()
        let importTask = try #require(controller.importTemplates(from: url, completion: { box.text = $0 }))
        await importTask.value
        #expect(box.text == "Imported 500 new, updated 0, skipped 0 templates.")
        #expect(controller.config.customMeetingTemplates.count == 500)
        let ids = controller.config.customMeetingTemplates.map(\.id)
        #expect(Set(ids).count == 500)
    }

    @Test("Export reports a failure")
    func exportReportsFailureWhenThePathCannotBeWritten() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        controller.updateConfig {
            $0.customMeetingTemplates = [makeTemplate("Weekly", prompt: "Review the week")]
        }

        let output = root
            .appendingPathComponent("missing-folder")
            .appendingPathComponent("out.json")
        let box = MessageBox()
        let export = controller.exportTemplates(to: output, completion: { box.text = $0 })
        await export.value

        #expect(box.text?.hasPrefix("Could not export the templates.") == true)
        #expect(FileManager.default.fileExists(atPath: output.path) == false)
    }

    @Test("An import names the templates whose prompt or icon changed")
    func importNamesTheReplacedTemplates() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        controller.updateConfig {
            $0.customMeetingTemplates = [
                CustomMeetingTemplate(
                    id: "standup",
                    name: "Standup",
                    prompt: "old",
                    icon: "square.and.pencil"
                ),
            ]
        }

        let url = root.appendingPathComponent("templates.json")
        try CustomMeetingTemplateCodec.encode([makeTemplate("Standup", prompt: "new")]).write(to: url)

        let box = MessageBox()
        let replaced = try #require(controller.importTemplates(from: url, completion: { box.text = $0 }))
        await replaced.value
        #expect(box.text == "Imported 0 new, updated 1, skipped 0 templates. Replaced the prompt or icon of: Standup.")

        let names = ["One", "Two", "Three", "Four", "Five", "Six"]
        controller.updateConfig {
            $0.customMeetingTemplates = names.map { name in
                CustomMeetingTemplate(id: name, name: name, prompt: "old", icon: "square.and.pencil")
            }
        }
        let sixURL = root.appendingPathComponent("six.json")
        try CustomMeetingTemplateCodec.encode(names.map { makeTemplate($0, prompt: "new") }).write(to: sixURL)

        box.text = nil
        let six = try #require(controller.importTemplates(from: sixURL, completion: { box.text = $0 }))
        await six.value
        let message = try #require(box.text)
        #expect(message.hasPrefix("Imported 0 new, updated 6, skipped 0 templates."))
        #expect(message.hasSuffix("Replaced the prompt or icon of: One, Two, Three, Four, Five and 1 more."))
        #expect(!message.contains("Six"))
    }

    @Test("A second import is refused while one runs")
    func secondImportWhileOneRunsIsRefused() async throws {
        let (controller, root) = try fixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let firstURL = root.appendingPathComponent("first.json")
        try CustomMeetingTemplateCodec.encode([makeTemplate("Gated", prompt: "Wait for the gate")]).write(to: firstURL)
        let laterURL = root.appendingPathComponent("later.json")
        try CustomMeetingTemplateCodec.encode([makeTemplate("Later", prompt: "Arrives later")]).write(to: laterURL)

        let started = OSAllocatedUnfairLock(initialState: false)
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let firstBox = MessageBox()
        let firstTask = controller.importTemplates(
            from: firstURL,
            read: { url in
                started.withLock { $0 = true }
                _ = release.wait(timeout: .now() + 30)
                return try CustomMeetingTemplateCodec.decode(Data(contentsOf: url))
            },
            completion: { firstBox.text = $0 }
        )
        let first = try #require(firstTask)
        for _ in 0..<500 where !started.withLock({ $0 }) {
            try await Task.sleep(for: .milliseconds(2))
        }
        #expect(started.withLock { $0 })

        let secondBox = MessageBox()
        let second = controller.importTemplates(from: laterURL, completion: { secondBox.text = $0 })
        #expect(second == nil)
        if let second {
            await second.value
        }
        #expect(secondBox.text == nil)

        release.signal()
        await first.value
        #expect(firstBox.text == "Imported 1 new, updated 0, skipped 0 templates.")

        // The same controller accepts an import once the first one has ended.
        let thirdBox = MessageBox()
        let third = try #require(controller.importTemplates(from: laterURL, completion: { thirdBox.text = $0 }))
        await third.value
        #expect(thirdBox.text == "Imported 1 new, updated 0, skipped 0 templates.")
    }

    @Test("A failed save is reported and the templates stay active")
    func templateImportReportsAFailedSave() async throws {
        let (controller, root) = try fixture()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let url = root.appendingPathComponent("templates.json")
        try CustomMeetingTemplateCodec.encode([makeTemplate("Weekly", prompt: "Review the week")]).write(to: url)

        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: root.path)

        let box = MessageBox()
        let task = try #require(controller.importTemplates(from: url, completion: { box.text = $0 }))
        await task.value

        let message = try #require(box.text)
        #expect(message.hasPrefix("Could not save the imported templates to config.json."))
        #expect(controller.config.customMeetingTemplates.map(\.name) == ["Weekly"])
    }
}
