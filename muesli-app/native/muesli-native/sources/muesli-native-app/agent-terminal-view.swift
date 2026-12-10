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
    /// The font SwiftTerm picked for the current view at 100%, the base every zoom scales from.
    @ObservationIgnored private var baseFont: NSFont?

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
        baseFont = view.font
        applyZoom(MuesliTheme.zoom.factor)
        state = .running
        view.startProcess(
            executable: plan.executable, args: plan.arguments,
            environment: plan.childEnvironment, currentDirectory: plan.workingDirectory)
    }

    /// Sizes the terminal font to the zoom. Only the font changes: the view and its process stay, and
    /// SwiftTerm recomputes the cell grid and tells the shell its new size, so the output reflows.
    /// The font setter clears any selection, so it runs only when the font really differs.
    func applyZoom(_ factor: CGFloat) {
        guard let view = terminalView, let baseFont else { return }
        let target = factor == 1
            ? baseFont
            : NSFont(descriptor: baseFont.fontDescriptor, size: baseFont.pointSize * factor) ?? baseFont
        if view.font != target {
            view.font = target
        }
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
    // A stored property, read when the parent builds this value, so a zoom change reaches
    // updateNSView. A read inside updateNSView alone would not be tracked.
    var zoom: CGFloat = MuesliTheme.zoom.factor

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        attach(to: container)
        session.applyZoom(zoom)
        return container
    }

    func updateNSView(_ container: NSView, context: Context) {
        attach(to: container)
        session.applyZoom(zoom)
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
