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
    /// stop still ends the listening through `deinit`.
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
    @discardableResult
    static func reload(configURL: URL, into controller: MuesliController) -> Bool {
        guard let words = DictionaryConfigFile.readBack(configURL),
              words != controller.config.customWords else { return false }
        controller.updateConfig { $0.customWords = words }
        return true
    }
}
