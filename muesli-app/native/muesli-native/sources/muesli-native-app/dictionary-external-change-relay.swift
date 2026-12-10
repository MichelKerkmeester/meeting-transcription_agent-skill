// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary External Change Relay
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Takes a dictionary another process (the command line) wrote to config.json into the running
/// app's copy when that process posts its notice. The app saves its whole config from memory on
/// any setting change, so without this its next save would write its older list over the new words.
@MainActor
final class DictionaryExternalChangeRelay {
    private let distributed: DistributedNotificationCenter
    private var observer: NSObjectProtocol?

    /// The observer holds the controller weakly and not the relay, so dropping the relay without a
    /// stop still ends the listening through `deinit`. The controller read the file before this
    /// listens, and a notice posted in between reached nobody, so the file is checked once here.
    /// That check ignores ids: a stored word without an id gets a new random one on every read, so
    /// comparing ids would save the whole config at every launch with no command line write behind it.
    init(controller: MuesliController, configURL: URL, distributed: DistributedNotificationCenter = .default()) {
        self.distributed = distributed
        observer = distributed.addObserver(
            forName: DictionaryChanges.crossProcessDidChange,
            object: nil,
            queue: .main
        ) { [weak controller] _ in
            MainActor.assumeIsolated {
                guard let controller else { return }
                DictionaryExternalChangeRelay.reload(configURL: configURL, into: controller)
            }
        }
        Self.reload(configURL: configURL, into: controller, ignoringIDs: true)
    }

    deinit {
        if let observer { distributed.removeObserver(observer) }
    }

    func stop() {
        if let observer {
            distributed.removeObserver(observer)
            self.observer = nil
        }
    }

    /// Reads only the dictionary of the file, with the strict decoder, and applies it through the
    /// same path a Dictionary screen edit takes. A file, key or value that cannot be read applies
    /// nothing, so a broken file never replaces the app's words with the built-in default. A list
    /// equal to the app's copy applies nothing either, so a notice alone never makes the app save.
    /// With `ignoringIDs` a list that differs from the app's copy only in ids also applies nothing.
    @discardableResult
    static func reload(configURL: URL, into controller: MuesliController, ignoringIDs: Bool = false) -> Bool {
        guard let words = DictionaryConfigFile.readBack(configURL) else { return false }
        let held = controller.config.customWords
        let same = ignoringIDs ? sameContent(words, held) : words == held
        guard !same else { return false }
        controller.updateConfig { $0.customWords = words }
        return true
    }

    /// Every stored field of a word except its id, in order.
    private static func sameContent(_ lhs: [CustomWord], _ rhs: [CustomWord]) -> Bool {
        lhs.count == rhs.count && zip(lhs, rhs).allSatisfy { a, b in
            a.word == b.word
                && a.replacement == b.replacement
                && a.matchingThreshold == b.matchingThreshold
                && a.addedAt == b.addedAt
                && a.tags == b.tags
        }
    }
}
