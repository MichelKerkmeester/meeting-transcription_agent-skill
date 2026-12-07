// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary File Operations
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

enum DictionaryFileOperation { case importing, exporting }

/// The controller and AppState outlive the Dictionary destination. Disk work stays
/// detached; operation guards, current-config merges, and completion UI stay on main.
@MainActor
extension MuesliController {
    @discardableResult
    func importDictionary(
        from url: URL,
        read: @escaping @Sendable (URL) throws -> CustomWordDictionaryCodec.DecodeResult = {
            try CustomWordDictionaryCodec.decodeReportingAdjustments(Data(contentsOf: $0))
        }
    ) -> Task<Void, Never>? {
        guard appState.dictionaryFileOperation == nil else { return nil }
        appState.dictionaryFileOperation = .importing
        appState.dictionaryFileMessage = nil
        return Task {
            defer { appState.dictionaryFileOperation = nil }
            do {
                let decoded = try await Task.detached(priority: .userInitiated) { try read(url) }.value
                let imported = decoded.words
                let result = CustomWordDictionaryCodec.merge(imported, into: config.customWords)
                let saved = updateConfig { $0.customWords = result.words }
                var message: String
                if result.addedCount + result.updatedCount == 0 {
                    message = imported.isEmpty
                        ? "The selected dictionary did not contain any entries."
                        : "All dictionary entries were already present."
                } else {
                    var details = ["Imported \(result.addedCount) new", "updated \(result.updatedCount)"]
                    if result.skippedCount > 0 { details.append("skipped \(result.skippedCount)") }
                    message = details.joined(separator: ", ") + " dictionary entries."
                }
                if !saved {
                    message = "Could not save the imported dictionary to config.json. The entries stay active until Muesli quits."
                } else if decoded.adjustedThresholdCount > 0 {
                    let count = decoded.adjustedThresholdCount
                    let noun = count == 1 ? "threshold" : "thresholds"
                    message += " Adjusted \(count) \(noun) to the 70% to 95% range."
                }
                appState.dictionaryFileMessage = message
            } catch {
                appState.dictionaryFileMessage = "Could not import the dictionary. \(error.localizedDescription)"
            }
        }
    }

    @discardableResult
    func exportDictionary(to url: URL) -> Task<Void, Never>? {
        guard appState.dictionaryFileOperation == nil else { return nil }
        appState.dictionaryFileOperation = .exporting
        appState.dictionaryFileMessage = nil
        let words = config.customWords
        return Task {
            defer { appState.dictionaryFileOperation = nil }
            do {
                try await Task.detached(priority: .userInitiated) {
                    try CustomWordDictionaryCodec.encode(words).write(to: url, options: .atomic)
                }.value
                appState.dictionaryFileMessage = "Exported \(words.count) dictionary entries."
            } catch {
                appState.dictionaryFileMessage = "Could not export the dictionary. \(error.localizedDescription)"
            }
        }
    }
}
