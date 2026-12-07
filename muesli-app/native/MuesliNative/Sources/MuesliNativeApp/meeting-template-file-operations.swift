// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Template File Operations
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Disk reads and writes stay detached. The config merge and the completion
/// message run on the main actor because callers refresh UI from them.
@MainActor
extension MuesliController {
    /// Controllers whose import has not finished yet. A second import would
    /// merge into a config the first one is about to replace, so it is refused.
    private static var runningImports: Set<ObjectIdentifier> = []

    @discardableResult
    func importTemplates(
        from url: URL,
        read: @escaping @Sendable (URL) throws -> [CustomMeetingTemplate] = {
            try CustomMeetingTemplateCodec.decode(Data(contentsOf: $0))
        },
        completion: @escaping @MainActor (String) -> Void
    ) -> Task<Void, Never>? {
        let id = ObjectIdentifier(self)
        // The claim is set before the task starts, so a caller in the same turn
        // is refused too.
        guard Self.runningImports.insert(id).inserted else { return nil }

        return Task {
            defer { Self.runningImports.remove(id) }
            do {
                let imported = try await Task.detached(priority: .userInitiated) { try read(url) }.value
                let result = CustomMeetingTemplateCodec.merge(imported, into: config.customMeetingTemplates)
                let saved = updateConfig { $0.customMeetingTemplates = result.templates }
                if !saved {
                    completion("Could not save the imported templates to config.json. They stay active until Muesli quits.")
                    return
                }
                let message: String
                if result.addedCount + result.updatedCount == 0 {
                    message = imported.isEmpty
                        ? "The selected file did not contain any templates."
                        : "All templates were already present."
                } else {
                    message = "Imported \(result.addedCount) new, updated \(result.updatedCount), skipped \(result.skippedCount) templates."
                        + Self.replacedNamesSentence(result.updatedNames)
                }
                completion(message)
            } catch {
                completion("Could not import the templates. \(error.localizedDescription)")
            }
        }
    }

    private static func replacedNamesSentence(_ names: [String]) -> String {
        guard !names.isEmpty else { return "" }
        var list = names.prefix(5).joined(separator: ", ")
        if names.count > 5 {
            list += " and \(names.count - 5) more"
        }
        return " Replaced the prompt or icon of: \(list)."
    }

    @discardableResult
    func exportTemplates(
        to url: URL,
        completion: @escaping @MainActor (String) -> Void
    ) -> Task<Void, Never> {
        let templates = config.customMeetingTemplates
        return Task {
            do {
                try await Task.detached(priority: .userInitiated) {
                    try CustomMeetingTemplateCodec.encode(templates).write(to: url, options: .atomic)
                }.value
                completion("Exported \(templates.count) templates.")
            } catch {
                completion("Could not export the templates. \(error.localizedDescription)")
            }
        }
    }
}
