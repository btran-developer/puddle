import AppKit
import PuddleCore
import SwiftUI

/// The same content as in the menu bar, in a window of its own: macOS hides icons in the menu bar when there is little room, and nothing can open that one but a click.
final class MainWindow {
    static let shared = MainWindow()
    private var state: AppState?
    private var agents: AgentDesk?
    private var window: NSWindow?

    func prepare(state: AppState, agents: AgentDesk) { (self.state, self.agents) = (state, agents) }

    /// Somebody new gets to see that something has opened. A test copy is started by scripts, where nobody looks.
    func welcome() { if state?.turnedOn == nil, TestCopy.current == nil { show() } }

    func show() {
        guard let state else { return }
        state.refresh()
        let window = window ?? make(state)
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func make(_ state: AppState) -> NSWindow {
        let host = NSHostingController(rootView: PanelView(state: state, agents: agents))
        // Follows the content, as the one in the menu bar does.
        host.sizingOptions = [.preferredContentSize]
        let window = PictureWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.title = "Puddle"
        window.isReleasedWhenClosed = false
        window.center()
        window.setFrameAutosaveName("Puddle")
        return window
    }
}

/// Hears from macOS when somebody opens Puddle again while it runs.
final class Doorman: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) { MainWindow.shared.welcome() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        MainWindow.shared.show()
        return false
    }
}
