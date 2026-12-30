import PuddleCore
import SwiftUI

/// The picture on the left, and what is pinned to it on the right.
struct PinView: View {
    static let listWidth: CGFloat = 270
    @Bindable var board: PinBoard
    @FocusState private var writing: Pin.ID?

    var body: some View {
        HStack(spacing: 0) {
            picture.padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .underPageBackgroundColor))
            Divider()
            list.frame(width: Self.listWidth)
        }
        .task { await board.load() }
        .onChange(of: board.chosen) { if writing != board.chosen { writing = board.chosen } }
        .onChange(of: writing) { old, new in
            board.leave(old)
            if let new { board.chosen = new } else if board.chosen == old { board.chosen = nil }
        }
    }

    // MARK: The picture

    @ViewBuilder private var picture: some View {
        if let image = board.image {
            GeometryReader { room in
                let size = Self.fit(CGSize(width: image.width, height: image.height), into: room.size)
                ZStack(alignment: .topLeading) {
                    Image(decorative: image, scale: 1).resizable().interpolation(.high)
                        .contentShape(.rect)
                        .onTapGesture(coordinateSpace: .local) { board.add(x: $0.x / size.width, y: $0.y / size.height) }
                        .accessibilityLabel(board.name)
                    ForEach(Array(zip(board.pins, 1...)), id: \.0.id) { pin, number in
                        Badge(number: number, isChosen: board.chosen == pin.id)
                            .position(x: pin.x * size.width, y: pin.y * size.height)
                            .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .named("picture")).onChanged { board.move(pin.id, x: $0.location.x / size.width, y: $0.location.y / size.height) })
                            .onTapGesture { board.chosen = pin.id }
                            .help(pin.text)
                    }
                }
                .coordinateSpace(.named("picture"))
                .frame(width: size.width, height: size.height)
                .position(x: room.size.width / 2, y: room.size.height / 2)
            }
        } else if board.isUnreadable {
            Text("This picture can't be shown.").foregroundStyle(.secondary)
        } else { ProgressView().controlSize(.small) }
    }

    static func fit(_ picture: CGSize, into room: CGSize) -> CGSize {
        let scale = min(room.width / max(1, picture.width), room.height / max(1, picture.height))
        return CGSize(width: max(1, picture.width * scale), height: max(1, picture.height * scale))
    }

    // MARK: The notes

    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            if board.pins.isEmpty {
                Text("Click a spot in the picture and write what's wrong there.").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(zip(board.pins, 1...)), id: \.0.id) { pin, number in
                        HStack(alignment: .top, spacing: 8) {
                            Badge(number: number, isChosen: board.chosen == pin.id).onTapGesture { board.chosen = pin.id }
                            TextField("What's wrong here?", text: Binding { pin.text } set: { board.write($0, for: pin.id) }, axis: .vertical)
                                .textFieldStyle(.plain).lineLimit(1...6).padding(.top, 3)
                                .focused($writing, equals: pin.id)
                                .onSubmit { writing = nil }
                                // A new pin is ready to be written on.
                                .onAppear { if board.chosen == pin.id { writing = pin.id } }
                                .accessibilityLabel("Note \(number)")
                            Button { board.remove(pin.id) } label: { Image(systemName: "xmark.circle.fill") }
                                .buttonStyle(.borderless).foregroundStyle(.tertiary).padding(.top, 3).help("Remove this note").accessibilityLabel("Remove note \(number)")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if board.canUndoRemoving { UndoLine(text: "Note removed.") { board.undoRemoving() } }
            if let problem = board.problem { Text(problem).font(.callout).foregroundStyle(Look.warm).fixedSize(horizontal: false, vertical: true) }
            Text(board.isCopied ? "Copied. Paste it to your agent." : "Saved as you type. An agent that knows Puddle can also be told to look at your notes.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button { Task { await board.copyForAgent() } } label: { Text("Copy for an Agent").frame(maxWidth: .infinity) }
                .controlSize(.large).buttonStyle(.borderedProminent).tint(Look.frog).disabled(!board.canCopy)
        }
        .padding(14)
    }
}

private struct Badge: View {
    let number: Int
    let isChosen: Bool

    var body: some View {
        Text(String(number)).font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(Color(red: 0.71, green: 0.31, blue: 0.16), in: .circle)
            .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
            .shadow(color: .black.opacity(isChosen ? 0.5 : 0.2), radius: isChosen ? 4 : 1.5)
            .contentShape(.circle)
    }
}
