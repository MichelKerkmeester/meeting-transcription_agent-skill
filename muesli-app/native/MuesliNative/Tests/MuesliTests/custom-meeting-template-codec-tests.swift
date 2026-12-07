// ───────────────────────────────────────────────────────────────
// MODULE: Custom Meeting Template Codec Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore

@Suite("Custom meeting template codec")
struct CustomMeetingTemplateCodecTests {

    private func makeTemplate(
        name: String,
        prompt: String,
        icon: String = "square.and.pencil"
    ) -> CustomMeetingTemplate {
        CustomMeetingTemplate(name: name, prompt: prompt, icon: icon)
    }

    @Test("encode writes a portable array without IDs")
    func encodeWritesPortableArrayWithoutIDs() throws {
        let templates = [
            makeTemplate(name: "Weekly", prompt: "Review the week", icon: "calendar"),
            makeTemplate(name: "Retro", prompt: "What went well", icon: "square.and.pencil"),
        ]

        let data = try CustomMeetingTemplateCodec.encode(templates)
        let json = String(decoding: data, as: UTF8.self)
        let objects = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])

        #expect(objects.count == 2)
        for object in objects {
            #expect(Set(object.keys) == ["name", "prompt", "icon"])
        }
        #expect(data.last == 0x0A)
        #expect(json.contains("\n"))
        let lines = json.split(separator: "\n", omittingEmptySubsequences: false)
        #expect(lines.contains { $0.first == " " || $0.first == "\t" })

        let empty = try CustomMeetingTemplateCodec.encode([])
        #expect(empty.last == 0x0A)
        let emptyObjects = try #require(JSONSerialization.jsonObject(with: empty) as? [Any])
        #expect(emptyObjects.isEmpty)
        let decodedEmpty = try CustomMeetingTemplateCodec.decode(empty)
        #expect(decodedEmpty.isEmpty)
    }

    @Test("round trip keeps name, prompt and icon")
    func roundTripKeepsNamePromptIcon() throws {
        let templates = [
            makeTemplate(name: "Weekly", prompt: "Summarize the week", icon: "calendar"),
            makeTemplate(name: "Retro", prompt: "What went well", icon: "square.and.pencil"),
        ]

        let data = try CustomMeetingTemplateCodec.encode(templates)
        let decoded = try CustomMeetingTemplateCodec.decode(data)

        #expect(decoded.count == templates.count)
        #expect(decoded.map(\.name) == templates.map(\.name))
        #expect(decoded.map(\.prompt) == templates.map(\.prompt))
        #expect(decoded.map(\.icon) == templates.map(\.icon))
        for (decodedTemplate, original) in zip(decoded, templates) {
            #expect(decodedTemplate.id != original.id)
        }
    }

    @Test("decode accepts the app config shape")
    func decodeAcceptsConfigShape() throws {
        let config = Data(
            #"{"custom_meeting_templates":[{"id":"abc","name":"A","prompt":"P","icon":"square.and.pencil"}],"other":1}"#.utf8
        )

        let templates = try CustomMeetingTemplateCodec.decode(config)

        #expect(templates.count == 1)
        #expect(templates[0].name == "A")
        #expect(templates[0].prompt == "P")
        #expect(templates[0].id != "abc")

        let withoutIcon = Data(#"[{"name":"B","prompt":"Q"}]"#.utf8)
        let fallbackTemplates = try CustomMeetingTemplateCodec.decode(withoutIcon)
        #expect(fallbackTemplates.count == 1)
        #expect(fallbackTemplates[0].icon == MeetingTemplates.customIconFallback)

        let empty = Data(#"{"custom_meeting_templates":[]}"#.utf8)
        let emptyTemplates = try CustomMeetingTemplateCodec.decode(empty)
        #expect(emptyTemplates.isEmpty)
    }

    @Test("merge adds, updates and skips entries")
    func mergeAddsUpdatesAndSkips() {
        let existingID = UUID().uuidString
        let existing = CustomMeetingTemplate(
            id: existingID,
            name: "Weekly",
            prompt: "old",
            icon: "square.and.pencil"
        )
        let imported = [
            makeTemplate(name: "weekly ", prompt: "new"),
            makeTemplate(name: "Retro", prompt: "r"),
            makeTemplate(name: "   ", prompt: "x"),
            makeTemplate(name: "Empty", prompt: "  "),
        ]

        let result = CustomMeetingTemplateCodec.merge(imported, into: [existing])

        #expect(result.addedCount == 1)
        #expect(result.updatedCount == 1)
        #expect(result.skippedCount == 2)
        #expect(result.templates.count == 2)
        #expect(result.templates[0].id == existingID)
        #expect(result.templates[0].name == "Weekly")
        #expect(result.templates[0].prompt == "new")
        #expect(result.templates[1].name == "Retro")
        #expect(result.templates[1].id != result.templates[0].id)

        let repeated = CustomMeetingTemplateCodec.merge(imported, into: result.templates)

        #expect(repeated.addedCount == 0)
        #expect(repeated.updatedCount == 0)
        #expect(repeated.skippedCount == imported.count)
        #expect(repeated.templates.map(\.id) == result.templates.map(\.id))

        let identical = makeTemplate(name: "Retro", prompt: "r")
        let unchanged = CustomMeetingTemplateCodec.merge([identical], into: result.templates)

        #expect(unchanged.addedCount == 0)
        #expect(unchanged.updatedCount == 0)
        #expect(unchanged.skippedCount == 1)
    }

    @Test("decode rejects a file that is not a template list")
    func decodeRejectsWrongShape() {
        let invalidFiles = [
            Data(#"{"foo":1}"#.utf8),
            Data("not json".utf8),
            Data("[1,2]".utf8),
            Data(#"[{"name":"only name"}]"#.utf8),
        ]

        for data in invalidFiles {
            #expect(throws: CustomMeetingTemplateCodec.Error.invalidFormat) {
                try CustomMeetingTemplateCodec.decode(data)
            }
        }

        #expect(
            CustomMeetingTemplateCodec.Error.invalidFormat.errorDescription
                == "The file is not a valid muesli template list."
        )
    }

    @Test("merge keeps the first of repeated names")
    func mergeKeepsFirstOfRepeatedNames() {
        let imported = [
            makeTemplate(name: "Weekly", prompt: "p1"),
            makeTemplate(name: "weekly", prompt: "p2"),
        ]

        let first = CustomMeetingTemplateCodec.merge(imported, into: [])

        #expect(first.addedCount == 1)
        #expect(first.updatedCount == 0)
        #expect(first.skippedCount == 1)
        #expect(first.templates.count == 1)
        #expect(first.templates[0].name == "Weekly")
        #expect(first.templates[0].prompt == "p1")

        let existing = [
            CustomMeetingTemplate(id: "id-1", name: "N", prompt: "p1", icon: "square.and.pencil"),
            CustomMeetingTemplate(id: "id-2", name: "N", prompt: "p2", icon: "square.and.pencil"),
        ]
        let reimported = [
            makeTemplate(name: "N", prompt: "p1"),
            makeTemplate(name: "N", prompt: "p2"),
        ]

        let second = CustomMeetingTemplateCodec.merge(reimported, into: existing)

        #expect(second.addedCount == 0)
        #expect(second.updatedCount == 0)
        #expect(second.skippedCount == 2)
        #expect(second.templates == existing)
    }

    @Test("merge reports the names of the templates it replaced")
    func mergeReportsTheNamesItReplaced() {
        let existing = [
            CustomMeetingTemplate(id: "id-1", name: "Weekly", prompt: "old", icon: "square.and.pencil"),
            CustomMeetingTemplate(id: "id-2", name: "Retro", prompt: "keep", icon: "square.and.pencil"),
            CustomMeetingTemplate(id: "id-3", name: "Focus", prompt: "old", icon: "square.and.pencil"),
            CustomMeetingTemplate(id: "id-4", name: "Standup", prompt: "old", icon: "square.and.pencil"),
        ]
        let imported = [
            makeTemplate(name: "Standup", prompt: "new"),
            makeTemplate(name: "Weekly", prompt: "new"),
            makeTemplate(name: "Focus", prompt: "old", icon: "calendar"),
            makeTemplate(name: "Retro", prompt: "keep", icon: "square.and.pencil"),
        ]

        let result = CustomMeetingTemplateCodec.merge(imported, into: existing)

        #expect(result.addedCount == 0)
        #expect(result.updatedCount == 3)
        #expect(result.skippedCount == 1)
        // The replaced names follow the imported file and not the stored list.
        #expect(result.updatedNames == ["Standup", "Weekly", "Focus"])
        #expect(result.templates.map(\.name) == ["Weekly", "Retro", "Focus", "Standup"])

        // An entry whose prompt and icon already match changes nothing, so it names nothing.
        let repeated = CustomMeetingTemplateCodec.merge(imported, into: result.templates)
        #expect(repeated.updatedCount == 0)
        #expect(repeated.updatedNames.isEmpty)
    }
}
