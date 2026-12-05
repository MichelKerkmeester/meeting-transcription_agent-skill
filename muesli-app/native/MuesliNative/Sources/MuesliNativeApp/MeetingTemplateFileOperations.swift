import Foundation
import MuesliCore

/// Disk reads and writes stay detached. The config merge and the completion
/// message run on the main actor because callers refresh UI from them.
@MainActor
extension MuesliController {
    @discardableResult
    func importTemplates(
        from url: URL,
        read: @escaping @Sendable (URL) throws -> [CustomMeetingTemplate] = {
            try CustomMeetingTemplateCodec.decode(Data(contentsOf: $0))
        },
        completion: @escaping @MainActor (String) -> Void
    ) -> Task<Void, Never> {
        Task {
            do {
                let imported = try await Task.detached(priority: .userInitiated) { try read(url) }.value
                let result = CustomMeetingTemplateCodec.merge(imported, into: config.customMeetingTemplates)
                updateConfig { $0.customMeetingTemplates = result.templates }
                let message: String
                if result.addedCount + result.updatedCount == 0 {
                    message = imported.isEmpty
                        ? "The selected file did not contain any templates."
                        : "All templates were already present."
                } else {
                    message = "Imported \(result.addedCount) new, updated \(result.updatedCount), skipped \(result.skippedCount) templates."
                }
                completion(message)
            } catch {
                completion("Could not import the templates. \(error.localizedDescription)")
            }
        }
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
