import PuddleCore
import SwiftUI

/// The packs, or the inside of one.
struct PacksView: View {
    let state: AppState
    let query: String
    @Binding var opened: String?
    @State private var name = ""

    var body: some View {
        if let pack = state.look.packs.first(where: { $0.path == opened }) {
            PackView(state: state, pack: pack) { opened = nil }.id(pack.path)
        } else {
            HStack(spacing: 8) {
                TextField("Name a new pack, such as Checkout bug", text: $name).textFieldStyle(.roundedBorder).onSubmit(start)
                Button("Start", action: start).disabled(Pack.folderName(name) == nil)
                    .help("New captures go into this pack until you finish it")
            }
            .padding(.horizontal, 12).padding(.bottom, 8)
            let packs = state.packs(matching: query)
            if packs.isEmpty {
                Text(state.look.packs.isEmpty ? "A pack gathers captures and notes for one job, to hand to a teammate or an agent." : "No pack has these words.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 24).frame(maxWidth: .infinity, minHeight: 120)
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) { ForEach(packs) { pack in PackRow(state: state, pack: pack) { opened = pack.path } } }.padding(.horizontal, 6).padding(.bottom, 6)
                }
                .frame(height: min(CGFloat(packs.count) * 58 + 6, 360))
            }
        }
    }

    private func start() {
        guard Pack.folderName(name) != nil else { return }
        Task {
            guard let path = await state.startPack(name) else { return }
            name = ""
            opened = path
        }
    }
}

private struct PackRow: View {
    let state: AppState
    let pack: Pack
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                if let first = pack.captures.first { Thumbnail(capture: first) } else {
                    RoundedRectangle(cornerRadius: 5).fill(.quaternary).frame(width: 60, height: 42).overlay { Image(systemName: "tray").foregroundStyle(.secondary) }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(pack.name).lineLimit(1).truncationMode(.middle).help(pack.name)
                    Text(pack.path == state.collectingPath ? "Collecting now. \(pack.summary)" : pack.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }
            .padding(6).frame(height: 56).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(isHovered ? AnyShapeStyle(.quaternary.opacity(0.6)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .onHover { isHovered = $0 }
        .contextMenu { PackMenu(state: state, pack: pack) }
    }
}

private struct PackMenu: View {
    let state: AppState
    let pack: Pack

    var body: some View {
        if pack.path == state.collectingPath { Button("Finish Collecting") { state.finishPack() } } else { Button("Collect Here") { state.collect(in: pack.path) } }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: pack.path)]) }
        Button("Save Report…") { state.saveReport(pack) }.disabled(pack.items.isEmpty)
        Divider()
        Button("Move Pack to Trash") { state.discardPack(pack) }
    }
}

private struct PackView: View {
    let state: AppState
    let pack: Pack
    let back: () -> Void
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Button(action: back) { Image(systemName: "chevron.left") }.buttonStyle(.borderless).help("Back to all packs").accessibilityLabel("All packs")
                Text(pack.name).font(.headline).lineLimit(1).truncationMode(.middle).help(pack.name)
                Text(pack.summary).font(.caption).foregroundStyle(.secondary).lineLimit(1).layoutPriority(1)
                Spacer(minLength: 0)
                Menu { PackMenu(state: state, pack: pack) } label: { Image(systemName: "ellipsis.circle") }
                    .menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize().help("Collect, save a report or throw this pack away").accessibilityLabel("More for this pack")
            }
            if pack.items.isEmpty {
                Text(pack.path == state.collectingPath ? "Take a screenshot or a recording. It comes in here." : "Nothing in this pack.")
                    .foregroundStyle(.secondary).frame(maxWidth: .infinity, minHeight: 90)
            } else {
                ScrollView {
                    // Not lazy, so that its height is known.
                    VStack(spacing: 8) { ForEach(pack.items) { PackItemRow(item: $0, state: state) } }
                }
                .frame(maxHeight: 330).fixedSize(horizontal: false, vertical: true)
            }
            if !pack.others.isEmpty {
                Text("Also in the folder: " + pack.others.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            HStack(spacing: 8) {
                TextField("Add a note", text: $note).textFieldStyle(.roundedBorder).onSubmit(addNote)
                if !note.allSatisfy(\.isWhitespace) { Button("Add", action: addNote) }
            }
            HStack(spacing: 8) {
                Button("Copy Report") { state.copyReport(pack) }.help("A PDF for a teammate, with stills in place of recordings")
                Button("Copy for an Agent") { state.copyForAgent(pack) }.help("The notes, and the paths of the pictures, as text")
                if state.isHandingOver { ProgressView().controlSize(.small) }
            }
            .disabled(pack.items.isEmpty || state.isHandingOver)
        }
        .padding(.horizontal, 12).padding(.bottom, 12)
    }

    private func addNote() {
        guard !note.allSatisfy(\.isWhitespace) else { return }
        state.addNote(note, to: pack)
        note = ""
    }
}

private struct PackItemRow: View {
    let item: Pack.Item
    let state: AppState

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            switch item {
            case .capture(let capture, let note):
                Thumbnail(capture: capture)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        time
                        if state.copied == capture.path { Text("Copied").font(.caption) }
                        if let pins = capture.pins { Button(pins.summary) { state.pin(capture) }.buttonStyle(.borderless).font(.caption) }
                    }
                    NoteField(prompt: "What does it show?", text: note?.text ?? "") { state.setNote($0, at: capture.path + ".txt", was: $1) }
                }
            case .note(let note):
                Image(systemName: "text.alignleft").foregroundStyle(.secondary).frame(width: 60, height: 42).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    time
                    NoteField(prompt: "Note", text: note.text) { state.setNote($0, at: note.path, was: $1) }
                }
            }
        }
        .contentShape(.rect)
        .contextMenu {
            if let capture = item.capture {
                Button("Open") { state.open(capture) }
                if capture.takesPins { Button("Pin Notes…") { state.pin(capture) } }
                if capture.kind == .recording { Button("Turn into Stills…") { state.showStills(capture) } }
                if let fix = state.fix(for: capture) { Button("Compare Before and After…") { state.compare(fix) } }
                Button("Copy") { state.copy(capture) }
                Button("Show in Finder") { state.reveal(capture) }
                Divider()
                Button("Put Back in the Puddle") { state.takeOut(capture) }
            }
            Button("Move to Trash") { state.discardFromPack(item.id) }
        }
    }

    private var time: some View {
        Text(item.made.formatted(.dateTime.month(.abbreviated).day().hour().minute().second())).font(.caption).foregroundStyle(.secondary).help((item.id as NSString).lastPathComponent)
    }
}

/// Saves by itself: a moment after the last key, and when the keyboard goes elsewhere.
private struct NoteField: View {
    let prompt: String
    let text: String
    /// The new text, and what was there before.
    let save: (String, String?) -> Void
    @State private var draft: String
    @State private var saved: String
    @State private var soon: Task<Void, Never>?
    @FocusState private var isFocused: Bool

    init(prompt: String, text: String, save: @escaping (String, String?) -> Void) {
        self.prompt = prompt
        self.text = text
        self.save = save
        _draft = State(initialValue: text)
        _saved = State(initialValue: text)
    }

    var body: some View {
        TextField(prompt, text: $draft, axis: .vertical).textFieldStyle(.plain).lineLimit(1...4)
            .focused($isFocused)
            .onSubmit(commit)
            .onChange(of: isFocused) { if !isFocused { commit() } }
            .onChange(of: draft) {
                soon?.cancel()
                // An emptied field may only be on its way to other words, so its note goes later, when somebody leaves it.
                guard isFocused, !Self.plain(draft).isEmpty else { return }
                soon = Task {
                    try? await Task.sleep(for: .milliseconds(800))
                    if !Task.isCancelled { commit() }
                }
            }
            // While somebody types, what they type counts.
            .onChange(of: text) { if !isFocused { (draft, saved) = (text, text) } }
            .onDisappear(perform: commit)
            .onReceive(NotificationCenter.default.publisher(for: AppState.lastCall)) { _ in commit() }
    }

    private static func plain(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func commit() {
        soon?.cancel()
        let new = Self.plain(draft)
        guard new != Self.plain(saved) else { return }
        save(new, saved.isEmpty ? nil : saved)
        saved = new
    }
}
