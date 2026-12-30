import AppKit
import Observation
import PuddleCore
import SwiftUI

/// Keeps hold of a file, to know where it is when somebody keeps it or puts it in a pack meanwhile.
final class FileHold {
    private let file: Int32

    init?(_ path: String) {
        file = Darwin.open(path, O_EVTONLY | O_CLOEXEC)
        if file < 0 { return nil }
    }

    var path: String? {
        var bytes = [UInt8](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(file, F_GETPATH, &bytes) == 0 else { return nil }
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }

    isolated deinit { close(file) }
}

/// One picture with its pins, while somebody works on them. Saves by itself.
@Observable
final class PinBoard {
    let name: String
    private(set) var pins: [Pin]
    private(set) var image: CGImage?
    private(set) var isUnreadable = false
    private(set) var problem: String?
    private(set) var isCopied = false
    /// Notes that somebody removed, the last one at the end, and where each was.
    private var removed: [(pin: Pin, index: Int)] = []
    /// The one whose words are being written.
    var chosen: Pin.ID?

    @ObservationIgnored private let state: AppState
    @ObservationIgnored private let capture: Capture
    @ObservationIgnored private let hold: FileHold?
    @ObservationIgnored private var soon: Task<Void, Never>?

    init(_ capture: Capture, state: AppState, image: CGImage? = nil) {
        self.state = state
        self.capture = capture
        self.image = image
        name = capture.name
        pins = capture.pins?.list ?? []
        hold = FileHold(capture.path)
    }

    /// Where the picture is now, as Puddle names it. macOS answers without the links on the way there.
    var path: String? { hold?.path.map(state.pond.own) }

    func load() async {
        guard image == nil else { return }
        image = await Self.read(capture.url)
        isUnreadable = image == nil
    }

    @concurrent private nonisolated static func read(_ picture: URL) async -> CGImage? { Marks.small(picture, side: 2800) }

    // MARK: Changing

    func add(x: Double, y: Double) {
        // One that is still empty was a click by mistake, and goes along. Another one in its place would lose the keyboard.
        if let chosen, pins.contains(where: { $0.id == chosen && $0.plain.isEmpty }) { return move(chosen, x: x, y: y) }
        guard pins.count < Pins.most else { return }
        let pin = Pin(x: x, y: y)
        pins.append(pin)
        chosen = pin.id
        changed()
    }

    func move(_ id: Pin.ID, x: Double, y: Double) {
        guard let index = pins.firstIndex(where: { $0.id == id }) else { return }
        pins[index].move(x: x, y: y)
        changed()
    }

    func write(_ text: String, for id: Pin.ID) {
        guard let index = pins.firstIndex(where: { $0.id == id }), pins[index].text != text else { return }
        pins[index].text = text
        changed()
    }

    func remove(_ id: Pin.ID) {
        if let index = pins.firstIndex(where: { $0.id == id }), !pins[index].plain.isEmpty { removed.append((pins[index], index)) }
        pins.removeAll { $0.id == id }
        if chosen == id { chosen = nil }
        changed()
    }

    /// Until the window is closed. Not while there is no room for one more.
    var canUndoRemoving: Bool { !removed.isEmpty && pins.count < Pins.most }

    func undoRemoving() {
        guard canUndoRemoving, let last = removed.popLast() else { return }
        pins.insert(last.pin, at: min(last.index, pins.count))
        changed()
    }

    /// A pin without words was a click by mistake.
    func leave(_ id: Pin.ID?) {
        guard let id, let pin = pins.first(where: { $0.id == id }), pin.plain.isEmpty else { return }
        remove(id)
    }

    // MARK: Saving

    private func changed() {
        isCopied = false
        soon?.cancel()
        soon = Task {
            try? await Task.sleep(for: .milliseconds(500))
            if !Task.isCancelled { await save() }
        }
    }

    func save() async {
        soon?.cancel()
        problem = await state.savePins(pins, on: path ?? capture.path)
    }

    /// When Puddle quits, and nothing waits for a task any more.
    func saveNow() {
        soon?.cancel()
        try? state.pond.setPins(pins, on: path ?? capture.path, now: .now)
    }

    var canCopy: Bool { pins.contains { !$0.plain.isEmpty } }

    func copyForAgent() async {
        await save()
        guard problem == nil, let text = await state.pinText(at: path ?? capture.path, pins: pins) else { return }
        NSPasteboard.general.clearContents()
        isCopied = NSPasteboard.general.setString(text, forType: .string)
    }
}

/// Puddle has no File menu, so nothing else answers Command-W.
final class PictureWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if super.performKeyEquivalent(with: event) { return true }
        guard event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command, event.charactersIgnoringModifiers?.lowercased() == "w" else { return false }
        performClose(nil)
        return true
    }
}

/// The windows with pictures to pin notes to, one for each picture.
final class PinWindows: NSObject, NSWindowDelegate {
    private var open: [(window: NSWindow, board: PinBoard)] = []

    func show(_ capture: Capture, state: AppState) {
        NSApp.activate()
        if let there = open.first(where: { $0.board.path == capture.path }) { return there.window.makeKeyAndOrderFront(nil) }
        let board = PinBoard(capture, state: state)
        let window = PictureWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = capture.name
        window.isReleasedWhenClosed = false
        // The view sets the window's smallest size, and overwrites `contentMinSize`.
        window.contentView = NSHostingView(rootView: PinView(board: board).frame(minWidth: 620, minHeight: 360))
        window.setContentSize(Self.size(for: Marks.size(of: capture.url), on: NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 800)))
        window.delegate = self
        window.center()
        open.append((window, board))
        window.makeKeyAndOrderFront(nil)
    }

    func saveNow() { for (_, board) in open { board.saveNow() } }

    /// Fits the picture beside the list of notes, at its own size if there is room.
    static func size(for picture: (width: Int, height: Int)?, on screen: NSSize) -> NSSize {
        let picture = picture ?? (1200, 800)
        let room = NSSize(width: screen.width * 0.85 - PinView.listWidth, height: screen.height * 0.8)
        let scale = min(1, room.width / CGFloat(picture.width), room.height / CGFloat(picture.height))
        return NSSize(width: max(620, CGFloat(picture.width) * scale + PinView.listWidth + 32), height: max(360, CGFloat(picture.height) * scale + 32))
    }

    func windowWillClose(_ notification: Notification) {
        guard let index = open.firstIndex(where: { $0.window === notification.object as? NSWindow }) else { return }
        let board = open.remove(at: index).board
        Task { await board.save() }
    }
}
