import ImageIO
import PuddleCore
import SwiftUI

/// A pack as pages to read: one PDF, which opens anywhere and needs no Puddle.
enum PackReport {
    struct Shown: Sendable {
        let image: CGImage
        /// When it was in the recording, or which part of a tall picture it is.
        let caption: String?
        /// Whether the next one goes below it and not beside it.
        var isPart = false
    }

    private static let margin: CGFloat = 48
    private static var page: CGSize { Locale.current.measurementSystem == .us ? CGSize(width: 612, height: 792) : CGSize(width: 595, height: 842) }

    fileprivate static var width: CGFloat { page.width - 2 * margin }

    static func write(_ pack: Pack, stills: [String: [Still]], to file: URL) async -> Bool {
        var box = CGRect(origin: .zero, size: page)
        guard let context = CGContext(file as CFURL, mediaBox: &box, [kCGPDFContextTitle: pack.name] as CFDictionary) else { return false }
        var top: CGFloat = 0
        func add(_ block: some View) {
            let renderer = ImageRenderer(content: block.frame(width: width, alignment: .leading).environment(\.colorScheme, .light))
            renderer.proposedSize = ProposedViewSize(width: width, height: nil)
            renderer.render { size, draw in
                if top - size.height < margin {
                    if top != 0 { context.endPDFPage() }
                    context.beginPDFPage(nil)
                    top = page.height - margin
                }
                context.saveGState()
                context.translateBy(x: margin, y: top - size.height)
                draw(context)
                context.restoreGState()
                top -= size.height + 22
            }
        }
        add(Title(pack: pack))
        for item in pack.items {
            // One after another, so that a large pack doesn't fill the memory.
            let shown = await pictures(of: item, stills: stills, room: width), isCut = shown.first?.isPart == true
            add(ItemBlock(item: item, shown: isCut ? Array(shown.prefix(1)) : shown, isMissing: item.capture != nil && shown.isEmpty))
            // In blocks of their own, so that they can go on over many pages.
            if isCut { for part in shown.dropFirst() { add(PictureBlock(shown: part, width: width, height: Slices.tallest)) } }
            for (pin, number) in zip(item.capture?.pins?.list ?? [], 1...) {
                for text in parts("\(number). \(pin.text)") { add(Text(text).font(.system(size: 12)).foregroundStyle(.black)) }
            }
            for text in rest(of: item) { add(Text(text).font(.system(size: 12)).foregroundStyle(.black)) }
        }
        if !pack.others.isEmpty {
            add(Text("Also in the folder: " + pack.others.joined(separator: ", ")).font(.system(size: 11)).foregroundStyle(.gray))
        }
        context.endPDFPage()
        context.closePDF()
        return FileManager.default.fileExists(atPath: file.path)
    }

    fileprivate static func text(of item: Pack.Item) -> String? {
        switch item {
        case .capture(_, let note): note?.text
        case .note(let note): note.text
        }
    }

    /// A long note goes on in blocks of its own, because one block has to fit on a page.
    fileprivate static func parts(_ text: String) -> [String] {
        var parts = [""]
        for line in text.split(separator: "\n", omittingEmptySubsequences: false).flatMap(pieces) {
            let last = parts[parts.count - 1]
            if last.count + line.count > 600 || last.count(where: { $0 == "\n" }) > 12 { parts.append(line) } else { parts[parts.count - 1] = last.isEmpty ? line : last + "\n" + line }
        }
        return parts
    }

    /// Cuts a long line between words, and inside one only when there is no space.
    private static func pieces(_ line: Substring) -> [String] {
        var pieces: [String] = [], rest = line
        while rest.count > 600 {
            let start = rest.prefix(600), end = start.lastIndex(of: " ").map { rest.index(after: $0) } ?? start.endIndex
            pieces.append(String(rest[..<end]))
            rest = rest[end...]
        }
        return pieces + [String(rest)]
    }

    private static func rest(of item: Pack.Item) -> [String] { text(of: item).map { Array(parts($0).dropFirst()) } ?? [] }

    @concurrent private nonisolated static func pictures(of item: Pack.Item, stills: [String: [Still]], room: CGFloat) async -> [Shown] {
        guard let capture = item.capture else { return [] }
        if capture.kind == .screenshot {
            let size = Marks.size(of: capture.url) ?? (0, 0)
            guard let small = Marks.small(capture.url, side: Slices.side(width: size.width, height: size.height)) else { return [] }
            let image = capture.pins.flatMap { Marks.draw($0.list, on: small) } ?? small
            guard let slices = Slices(width: image.width, height: image.height, room: room) else { return [Shown(image: image, caption: nil)] }
            return zip(slices.parts, 1...).compactMap { rows, number in
                image.cropping(to: CGRect(x: 0, y: rows.lowerBound, width: image.width, height: rows.count))
                    .map { Shown(image: $0, caption: "Part \(number) of \(slices.parts.count)", isPart: true) }
            }
        }
        return (stills[capture.path] ?? []).compactMap { still in Marks.small(URL(fileURLWithPath: still.path), side: 900).map { Shown(image: $0, caption: "At \(still.clock)") } }
    }

    // MARK: Blocks

    private struct Title: View {
        let pack: Pack

        var body: some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(pack.name).font(.system(size: 24, weight: .bold)).foregroundStyle(.black)
                Text("\(pack.summary). Started \(pack.started.formatted(date: .long, time: .shortened)).").font(.system(size: 12)).foregroundStyle(.gray)
            }
        }
    }

    private struct ItemBlock: View {
        let item: Pack.Item
        let shown: [Shown]
        let isMissing: Bool

        private var kind: String {
            guard let capture = item.capture else { return "Note" }
            return capture.kind == .screenshot ? "Screenshot" : "Recording"
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(kind).font(.system(size: 12, weight: .semibold)).foregroundStyle(.black)
                    Text(item.made.formatted(date: .abbreviated, time: .standard)).font(.system(size: 11)).foregroundStyle(.gray)
                }
                if let text = PackReport.text(of: item), let first = PackReport.parts(text).first, !first.isEmpty {
                    Text(first).font(.system(size: 12)).foregroundStyle(.black).fixedSize(horizontal: false, vertical: true)
                }
                if isMissing, let capture = item.capture {
                    Text("\(capture.name) can't be shown here.").font(.system(size: 11)).foregroundStyle(.gray)
                }
                if shown.count == 1 {
                    PictureBlock(shown: shown[0], width: PackReport.width, height: shown[0].isPart ? Slices.tallest : 420)
                } else {
                    ForEach(Array(stride(from: 0, to: shown.count, by: 2)), id: \.self) { start in
                        HStack(alignment: .top, spacing: 10) { ForEach(start..<min(start + 2, shown.count), id: \.self) { PictureBlock(shown: shown[$0], width: (PackReport.width - 10) / 2, height: 160) } }
                    }
                }
            }
        }
    }

    private struct PictureBlock: View {
        let shown: Shown
        let width: CGFloat
        let height: CGFloat

        var body: some View {
            VStack(alignment: .leading, spacing: 2) {
                // The border comes before the frame, or it surrounds the room beside the picture, too.
                Image(decorative: shown.image, scale: 1).resizable().scaledToFit()
                    .border(Color(white: 0.8), width: 0.5)
                    .frame(maxWidth: min(width, CGFloat(shown.image.width)), maxHeight: min(height, CGFloat(shown.image.height)), alignment: .leading)
                if let caption = shown.caption { Text(caption).font(.system(size: 10)).foregroundStyle(.gray) }
            }
        }
    }
}
