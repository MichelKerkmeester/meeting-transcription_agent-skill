// ───────────────────────────────────────────────────────────────
// MODULE: Agent Terminal View
// ───────────────────────────────────────────────────────────────
import AppKit
import Observation
import SwiftTerm
import SwiftUI

/// Owns the one shell of the Agent terminal. The dashboard builds a fresh screen each time the
/// operator switches tabs, so the terminal view lives here and the screen only hosts it. The
/// session holds no terminal and no process until `start` runs, and `start` runs only from a click.
@MainActor @Observable
final class AgentTerminalSession: NSObject, LocalProcessTerminalViewDelegate {
    enum State: Equatable {
        case idle
        case running
        case exited(Int32?)
    }

    static let shared = AgentTerminalSession()

    private(set) var state: State = .idle
    @ObservationIgnored private(set) var terminalView: LocalProcessTerminalView?

    override init() {
        super.init()
        // Quitting the app hangs the shell up, so an agent never outlives the window that showed it.
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hangUp() }
        }
    }

    /// Starts the shell of the plan in a new terminal view, replacing one that has exited.
    func start(plan: AgentTerminalLaunchPlan) {
        guard state != .running else { return }
        let view = LocalProcessTerminalView(frame: NSRect(x: 0, y: 0, width: 800, height: 500))
        view.processDelegate = self
        terminalView = view
        state = .running
        view.startProcess(
            executable: plan.executable, args: plan.arguments,
            environment: plan.childEnvironment, currentDirectory: plan.workingDirectory)
    }

    /// Sends the hangup a closing terminal window would send. An interactive shell ignores SIGTERM
    /// and exits on SIGHUP, taking its jobs with it.
    func hangUp() {
        guard state == .running, let pid = terminalView?.process.shellPid, pid > 0 else { return }
        kill(pid, SIGHUP)
    }

    func sizeChanged(source: LocalProcessTerminalView, newCols: Int, newRows: Int) {}

    func setTerminalTitle(source: LocalProcessTerminalView, title: String) {}

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

    func processTerminated(source: TerminalView, exitCode: Int32?) {
        guard source === terminalView else { return }
        state = .exited(exitCode)
    }

    func processFailedToStart(source: TerminalView, error: LocalProcessError) {
        guard source === terminalView else { return }
        state = .exited(nil)
    }
}

/// Shows the session's terminal view inside SwiftUI. The terminal view is the session's and not
/// this wrapper's, so leaving the tab and coming back shows the same shell.
struct AgentTerminalView: NSViewRepresentable {
    let session: AgentTerminalSession

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        attach(to: container)
        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        attach(to: container)
    }

    private func attach(to container: NSView) {
        guard let terminal = session.terminalView, terminal.superview !== container else { return }
        terminal.removeFromSuperview()
        terminal.frame = container.bounds
        terminal.autoresizingMask = [.width, .height]
        container.addSubview(terminal)
        DispatchQueue.main.async { terminal.window?.makeFirstResponder(terminal) }
    }
}
