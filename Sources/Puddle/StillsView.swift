import AppKit
import Observation
import PuddleCore
import SwiftUI

/// A recording as stepping stones: one still for each time the screen changed, and which of them somebody wants.
@Observable
final class StillsBoard {
    let recording: Capture
    /// Nothing while they are being made, and empty when the recording can't be read.
    private(set) var stills: [Still]?
    private(set) var left: Set<String> = []
    private(set) var said: String?

    init(_ recording: Capture, stills: [Still]? = nil) { (self.recording, self.stills) = (recording, stills) }

    func load(from scratch: Scratch) async { if stills == nil { stills = await scratch.steps(of: recording) } }

    var chosen: [Still] { (stills ?? []).filter { !left.contains($0.path) } }

    func toggle(_ still: Still) {
        if left.remove(still.path) == nil { left.insert(still.path) }
        said = nil
    }

    func copyPictures() {
        let items = chosen.map { still in
            let item = NSPasteboardItem()
            item.setString(URL(fileURLWithPath: still.path).absoluteString, forType: .fileURL)
            // Alone, it can also go where only a picture is taken.
            if chosen.count == 1, let picture = FileManager.default.contents(atPath: still.path) { item.setData(picture, forType: NSPasteboard.PasteboardType("public.jpeg")) }
            return item
        }
        NSPasteboard.general.clearContents()
        said = NSPasteboard.general.writeObjects(items) ? (items.count == 1 ? "Copied 1 still. Paste it into a message or a folder." : "Copied \(items.count) stills. Paste them into a message or a folder.") : "Could not copy them."
    }

    func copyForAgent() {
        NSPasteboard.general.clearContents()
        said = NSPasteboard.general.setString(recording.stepText(chosen, isAll: left.isEmpty), forType: .string) ? "Copied. Paste it to your agent." : "Could not copy this."
    }
}

struct StillsView: View {
    @Bindable var board: StillsBoard
    let scratch: Scratch

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let stills = board.stills {
                    if stills.isEmpty { Text("This recording can't be read.").foregroundStyle(.secondary) } else { grid(stills) }
                } else { ProgressView("Looking for what changed…").controlSize(.small) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .underPageBackgroundColor))
            Divider()
            bar
        }
        .task { await board.load(from: scratch) }
    }

    private func grid(_ stills: [Still]) -> some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(stills, id: \.path) { still in
                    StillCell(still: still, isChosen: !board.left.contains(still.path)) { board.toggle(still) }
                }
            }
            .padding(16)
        }
    }

    private var bar: some View {
        HStack(spacing: 10) {
            Text(board.said ?? hint).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("Copy for an Agent") { board.copyForAgent() }.help("The paths of the stills and when each was, as text")
            Button("Copy Pictures") { board.copyPictures() }.buttonStyle(.borderedProminent).tint(Look.frog).help("To paste into a bug report, a message or a folder")
        }
        .disabled(board.chosen.isEmpty)
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    private var hint: String {
        guard let count = board.stills?.count, count > 0 else { return "" }
        if count == 1 { return "Nothing changed enough for a second still." }
        return (count >= Still.mostSteps ? "The \(Still.mostSteps) largest changes. " : "") + "Click a still to leave it out."
    }
}

private struct StillCell: View {
    let still: Still
    let isChosen: Bool
    let toggle: () -> Void
    @State private var picture: CGImage?

    var body: some View {
        VStack(spacing: 6) {
            Button(action: toggle) {
                ZStack(alignment: .topTrailing) {
                    if let picture { Image(decorative: picture, scale: 1).resizable().interpolation(.high).scaledToFit() } else { Rectangle().fill(.quaternary).aspectRatio(16 / 10, contentMode: .fit) }
                    Image(systemName: isChosen ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(.white, isChosen ? Look.frog : .black.opacity(0.4)).padding(6)
                }
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .opacity(isChosen ? 1 : 0.45)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .onDrag { NSItemProvider(contentsOf: URL(fileURLWithPath: still.path)) ?? NSItemProvider() }
            .help(isChosen ? "Click to leave this one out, or drag it into another app" : "Click to take this one, too")
            .accessibilityLabel("Still at \(still.clock)").accessibilityAddTraits(isChosen ? .isSelected : [])
            Text(still.clock).font(.callout).monospacedDigit().foregroundStyle(.secondary)
        }
        .task(id: still.path) { picture = await Self.read(still.path) }
    }

    @concurrent private nonisolated static func read(_ path: String) async -> CGImage? { Marks.small(URL(fileURLWithPath: path), side: 700) }
}

/// One window for each recording.
final class StillsWindows: NSObject, NSWindowDelegate {
    static let size = NSSize(width: 780, height: 560)
    private var open: [String: NSWindow] = [:]

    func show(_ recording: Capture, state: AppState) {
        NSApp.activate()
        if let there = open[recording.path] { return there.makeKeyAndOrderFront(nil) }
        let window = PictureWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Stills from \(recording.name)"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: StillsView(board: StillsBoard(recording), scratch: state.scratch).frame(minWidth: 520, minHeight: 320))
        window.setContentSize(Self.size)
        window.delegate = self
        window.center()
        open[recording.path] = window
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        open = open.filter { $0.value !== window }
    }
}
