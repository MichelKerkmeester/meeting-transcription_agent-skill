// ───────────────────────────────────────────────────────────────
// MODULE: Custom Meeting Template Codec
// ───────────────────────────────────────────────────────────────
import Foundation

/// Portable import/export support for custom meeting templates.
/// The decoder also accepts an app `config.json` object holding the same array
/// under `custom_meeting_templates`.
package enum CustomMeetingTemplateCodec {
    package struct MergeResult: Equatable {
        package let templates: [CustomMeetingTemplate]
        package let addedCount: Int
        package let updatedCount: Int
        package let skippedCount: Int
        /// Existing names of the templates whose prompt or icon a merge replaced.
        package let updatedNames: [String]

        package init(
            templates: [CustomMeetingTemplate],
            addedCount: Int,
            updatedCount: Int,
            skippedCount: Int,
            updatedNames: [String] = []
        ) {
            self.templates = templates
            self.addedCount = addedCount
            self.updatedCount = updatedCount
            self.skippedCount = skippedCount
            self.updatedNames = updatedNames
        }
    }

    package enum Error: Swift.Error, Equatable, LocalizedError {
        case invalidFormat

        package var errorDescription: String? {
            "The file is not a valid muesli template list."
        }
    }

    /// Decodes either a portable template array or an app `config.json` object.
    package static func decode(_ data: Data) throws -> [CustomMeetingTemplate] {
        let decoder = JSONDecoder()

        if let portableTemplates = try? decoder.decode([PortableTemplate].self, from: data) {
            return portableTemplates.map { makeTemplate(from: $0) }
        }

        if let config = try? decoder.decode(ConfigShape.self, from: data) {
            return config.templates.map { makeTemplate(from: $0) }
        }

        throw Error.invalidFormat
    }

    /// Encodes a portable template array without app-specific IDs.
    package static func encode(_ templates: [CustomMeetingTemplate]) throws -> Data {
        let portableTemplates = templates.map(PortableEncodedTemplate.init)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var data = try encoder.encode(portableTemplates)
        data.append(Data("\n".utf8))
        return data
    }

    /// Merges imported templates into the current list by normalized name.
    /// Existing IDs and names are preserved when an entry is updated.
    package static func merge(
        _ imported: [CustomMeetingTemplate],
        into existing: [CustomMeetingTemplate]
    ) -> MergeResult {
        var templates = existing
        var indicesByName: [String: Int] = [:]
        for (index, template) in templates.enumerated() {
            let key = normalizedNameKey(template.name)
            guard !key.isEmpty else { continue }
            // The first match wins, so a re-import of an own export changes nothing.
            if indicesByName[key] == nil {
                indicesByName[key] = index
            }
        }

        var addedCount = 0
        var updatedCount = 0
        var skippedCount = 0
        var seenImportedKeys: Set<String> = []
        var updatedNames: [String] = []

        for importedTemplate in imported {
            let name = importedTemplate.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let prompt = importedTemplate.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !prompt.isEmpty else {
                skippedCount += 1
                continue
            }

            let key = normalizedNameKey(name)
            // The first entry wins, so a name repeated in one file changes nothing.
            guard seenImportedKeys.insert(key).inserted else {
                skippedCount += 1
                continue
            }

            if let index = indicesByName[key] {
                let template = templates[index]
                if template.prompt == importedTemplate.prompt && template.icon == importedTemplate.icon {
                    skippedCount += 1
                } else {
                    templates[index] = CustomMeetingTemplate(
                        id: template.id,
                        name: template.name,
                        prompt: importedTemplate.prompt,
                        icon: importedTemplate.icon
                    )
                    updatedNames.append(template.name)
                    updatedCount += 1
                }
            } else {
                indicesByName[key] = templates.count
                // Imported files carry no usable identity, so a new entry
                // receives a fresh ID.
                templates.append(
                    CustomMeetingTemplate(
                        name: name,
                        prompt: importedTemplate.prompt,
                        icon: importedTemplate.icon
                    )
                )
                addedCount += 1
            }
        }

        // Names follow the imported file, so a message reads in the order that file lists.
        return MergeResult(
            templates: templates,
            addedCount: addedCount,
            updatedCount: updatedCount,
            skippedCount: skippedCount,
            updatedNames: updatedNames
        )
    }

    private struct ConfigShape: Decodable {
        let templates: [PortableTemplate]

        enum CodingKeys: String, CodingKey {
            case templates = "custom_meeting_templates"
        }
    }

    private struct PortableTemplate: Decodable {
        let name: String
        let prompt: String
        let icon: String?
    }

    private struct PortableEncodedTemplate: Encodable {
        let name: String
        let prompt: String
        let icon: String

        init(_ template: CustomMeetingTemplate) {
            self.name = template.name
            self.prompt = template.prompt
            self.icon = template.icon
        }
    }

    private static func makeTemplate(from entry: PortableTemplate) -> CustomMeetingTemplate {
        CustomMeetingTemplate(
            name: entry.name,
            prompt: entry.prompt,
            icon: entry.icon ?? MeetingTemplates.customIconFallback
        )
    }

    private static func normalizedNameKey(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }
}
