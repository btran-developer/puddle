import AppKit
import PuddleCore
import SwiftUI

/// A picture of what was wrong with one of the fix laid over it, or beside it when they have different shapes.
struct CompareView: View {
    static let barHeight: CGFloat = 104
    let fix: Fix
    let before: CGImage?
    let after: CGImage?
    /// Returns what went wrong.
    let answer: (Tie.Verdict) async -> String?
    /// How much of the first picture is seen, from the left.
    @State private var share = 0.5
    @State private var isAnswered = false
    /// What came of the answer.
    @State var said: AppState.Message?

    private var linesUp: Bool {
        guard let before, let after else { return false }
        return Fix.lineUp((before.width, before.height), (after.width, after.height))
    }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let before, let after {
                    if linesUp { laidOver(before, after) } else { HStack(alignment: .top, spacing: 12) { alone(before, "Before"); alone(after, "After") } }
                } else { Text("One of the pictures can't be shown.").foregroundStyle(.secondary) }
            }
            .padding(16).frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .underPageBackgroundColor))
            Divider()
            bar.frame(height: Self.barHeight)
        }
    }

    private func laidOver(_ before: CGImage, _ after: CGImage) -> some View {
        GeometryReader { room in
            let size = PinView.fit(CGSize(width: after.width, height: after.height), into: room.size)
            ZStack(alignment: .topLeading) {
                Image(decorative: after, scale: 1).resizable().interpolation(.high)
                Image(decorative: before, scale: 1).resizable().interpolation(.high)
                    .mask(alignment: .leading) { Rectangle().frame(width: size.width * share) }
                Rectangle().fill(Look.warm).frame(width: 3).offset(x: size.width * share - 1.5)
            }
            .frame(width: size.width, height: size.height)
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0).onChanged { share = min(1, max(0, $0.location.x / size.width)) })
            .accessibilityElement().accessibilityLabel("Before on the left, after on the right")
            .position(x: room.size.width / 2, y: room.size.height / 2)
        }
    }

    private func alone(_ image: CGImage, _ title: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.callout).fontWeight(.medium)
            Image(decorative: image, scale: 1).resizable().interpolation(.high).scaledToFit()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var bar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("Before")
                Slider(value: $share, in: 0...1).labelsHidden().accessibilityLabel("How much of the first picture is shown")
                Text("After")
            }
            .font(.callout).opacity(linesUp ? 1 : 0).allowsHitTesting(linesUp)
            HStack(spacing: 10) {
                if let said {
                    if said.isProblem { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Look.warm).accessibilityLabel("Problem") }
                    Text(said.text).lineLimit(3).help(said.text)
                } else {
                    Text(fix.note ?? "The agent wrote nothing about it.").foregroundStyle(fix.note == nil ? .secondary : .primary).lineLimit(2).help(fix.note ?? "")
                }
                Spacer(minLength: 8)
                Button("Not Yet") { give(.notYet) }.disabled(isAnswered).help("Then pin notes to the new picture to say why")
                Button("Looks Right") { give(.looksRight) }.buttonStyle(.borderedProminent).tint(Look.frog).disabled(isAnswered).help("Keeps both pictures")
            }
        }
        .padding(.horizontal, 16)
    }

    private func give(_ verdict: Tie.Verdict) {
        isAnswered = true
        Task {
            if let problem = await answer(verdict) {
                said = .init(text: problem, isProblem: true)
                isAnswered = false
            } else { said = .init(text: verdict == .looksRight ? "Both pictures are kept." : "Now pin what is still wrong.") }
        }
    }
}

/// One window for each fix that somebody looks at.
final class CompareWindows: NSObject, NSWindowDelegate {
    private var open: [String: NSWindow] = [:]

    func show(_ fix: Fix, state: AppState) {
        NSApp.activate()
        if let there = open[fix.id] { return there.makeKeyAndOrderFront(nil) }
        Task {
            let before = await Self.read(fix.before.url), after = await Self.read(fix.after.url)
            // Pressed twice before it was there.
            if let there = open[fix.id] { return there.makeKeyAndOrderFront(nil) }
            let window = PictureWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = fix.before.name
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: CompareView(fix: fix, before: before, after: after) { [weak window] verdict in
                if let problem = await state.answerFix(fix, verdict) { return problem }
                Task {
                    // Long enough to read what came of it.
                    if verdict == .looksRight { try? await Task.sleep(for: .seconds(1.5)) }
                    window?.close()
                }
                return nil
            }.frame(minWidth: 520, minHeight: 380))
            window.setContentSize(Self.size(for: after, on: NSScreen.main?.visibleFrame.size ?? NSSize(width: 1280, height: 800)))
            window.delegate = self
            window.center()
            open[fix.id] = window
            window.makeKeyAndOrderFront(nil)
        }
    }

    static func size(for picture: CGImage?, on screen: NSSize) -> NSSize {
        let width = CGFloat(picture?.width ?? 1000), height = CGFloat(picture?.height ?? 700)
        let scale = min(1, screen.width * 0.8 / width, (screen.height * 0.8 - CompareView.barHeight) / height)
        return NSSize(width: max(520, width * scale + 32), height: max(380, height * scale + 33 + CompareView.barHeight))
    }

    @concurrent private nonisolated static func read(_ picture: URL) async -> CGImage? { Marks.small(picture, side: 2800) }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        open = open.filter { $0.value !== window }
    }
}
