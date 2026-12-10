// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Change Relay
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Turns the notice another process sends after it changed a speaker name (the command line)
/// into the in-process notice the meeting view and the People page already listen to.
@MainActor
final class SpeakerNameChangeRelay {
    private let distributed: DistributedNotificationCenter
    private let local: NotificationCenter
    private var observer: NSObjectProtocol?

    init(distributed: DistributedNotificationCenter = .default(), local: NotificationCenter = .default) {
        self.distributed = distributed
        self.local = local
        observer = distributed.addObserver(
            forName: SpeakerNameChanges.crossProcessDidChange,
            object: nil,
            queue: .main
        ) { [local] _ in
            local.post(name: SpeakerNameChanges.didChange, object: nil)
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
}
