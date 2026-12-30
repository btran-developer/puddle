import PuddleCore
import SwiftUI

/// What somebody just did, for as long as it can be taken back.
struct Undoable: Identifiable {
    enum Kind {
        case move(Move)
        /// It only looks gone until its time is over: Puddle may not reach a file that is in the Trash.
        case trash(_ path: String, wasCollecting: Bool, @Sendable (Pond, String) throws -> Void)
    }
    static let seconds = 10.0
    let id = UUID()
    let text: String
    let kind: Kind
}

extension AppState {
    func keep(_ capture: Capture) { move(capture, "Moved to Kept.") { try $0.keep($1) } }
    func letGo(_ capture: Capture) { move(capture, "Put back in the puddle.") { try $0.letGo($1, now: .now) } }
    func add(_ capture: Capture, to pack: Pack) { move(capture, "Moved to “\(pack.name)”.") { try $0.add($1, toPack: pack.path) } }
    func takeOut(_ capture: Capture) { letGo(capture) }

    func discard(_ capture: Capture) { trash(capture.path, "Moved to the Trash.") { try $0.discard($1) } }
    func discardFromPack(_ path: String) { trash(path, "Moved to the Trash.") { try $0.discardFromPack($1) } }
    func discardPack(_ pack: Pack) {
        let wasCollecting = collectingPath == pack.path
        if wasCollecting { finishPack() }
        trash(pack.path, "Moved “\(pack.name)” to the Trash.", wasCollecting: wasCollecting) { try $0.discardPack($1) }
    }

    private func move(_ capture: Capture, _ text: String, _ change: @escaping @Sendable (Pond, String) throws -> String) {
        Task {
            let answer = await keeper.moving(capture.path, change)
            tellProblem(answer.problem)
            if let move = answer.move { offer(Undoable(text: text, kind: .move(move))) }
            refresh()
        }
    }

    private func trash(_ path: String, _ text: String, wasCollecting: Bool = false, _ change: @escaping @Sendable (Pond, String) throws -> Void) {
        offer(Undoable(text: text, kind: .trash(path, wasCollecting: wasCollecting, change)))
    }

    func undo() {
        guard let last = takeUndoable() else { return }
        switch last.kind {
        case .move(let move):
            Task {
                tellProblem(await keeper.change([move.now]) { pond, _ in try pond.undo(move) })
                refresh()
            }
        case .trash(let path, let wasCollecting, _):
            // Unless another pack was started since.
            if wasCollecting, collectingPath == nil { collect(in: path) }
        }
    }
}

/// Says what was done, with a way back.
struct UndoLine: View {
    let text: String
    let undo: () -> Void

    var body: some View {
        HStack {
            Text(text).font(.callout).lineLimit(1).truncationMode(.middle).help(text)
            Spacer(minLength: 8)
            Button("Undo", action: undo).controlSize(.small).help("Undo (Command-Z)")
        }
        .background { UndoKey(undo: undo) }
    }
}

/// Command-Z, for windows of an app without an Edit menu. While somebody types, it takes back what they typed.
private struct UndoKey: View {
    let undo: () -> Void

    var body: some View {
        Button("") {
            if let typing = NSApp.keyWindow?.firstResponder as? NSTextView, let typed = typing.undoManager, typed.canUndo { typed.undo() } else { undo() }
        }
        .keyboardShortcut("z").buttonStyle(.plain).opacity(0).accessibilityHidden(true)
    }
}
