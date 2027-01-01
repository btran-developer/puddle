import AVFoundation
import AppKit
import PDFKit
import PuddleCore
import SwiftUI
import Synchronization

/// A folder of its own, with a Trash that is only a folder.
private struct Sandbox {
    nonisolated struct Bin: Trashing {
        let folder: String
        func trash(_ path: String) throws { try FileManager.default.moveItem(atPath: path, toPath: folder + "/" + (path as NSString).lastPathComponent) }
    }

    /// Behind a link, since macOS has /var for /private/var. So the checks also see what happens with a Pictures folder that is a link to another disk.
    let root = NSTemporaryDirectory() + "puddle-" + UUID().uuidString
    let pond: Pond
    var desktop: String { root + "/Desktop" }

    init() throws {
        pond = Pond(root: root + "/Puddle", stamps: FileStamps(), trash: Bin(folder: root + "/Bin"))
        try pond.prepare()
        for folder in ["/Desktop", "/Bin"] { try FileManager.default.createDirectory(atPath: root + folder, withIntermediateDirectories: true) }
    }

    func make(_ name: String, isMarked: Bool = true, color: NSColor = .systemTeal, text: String? = nil) throws -> String {
        let path = desktop + "/" + name
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 240, pixelsHigh: 168, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        color.setFill()
        NSRect(x: 0, y: 0, width: 240, height: 168).fill()
        NSColor.white.withAlphaComponent(0.8).setFill()
        if let text {
            NSRect(x: 0, y: 0, width: 240, height: 168).fill()
            (text as NSString).draw(at: NSPoint(x: 12, y: 70), withAttributes: [.font: NSFont.systemFont(ofSize: 26), .foregroundColor: NSColor.black])
        } else { for line in 0..<4 { NSRect(x: 24, y: 30 + line * 28, width: 190 - line * 30, height: 12).fill() } }
        NSGraphicsContext.restoreGraphicsState()
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        if isMarked { _ = Attribute.write(Data([1]), Attribute.screenshot, on: path) }
        return path
    }

    /// A recording of three seconds: teal, then orange, then teal with a white window.
    func film(_ path: String) async throws {
        try await film(path, width: 640, height: 360, seconds: [{ Self.fill($0, isOrange: false) }, { Self.fill($0, isOrange: true) }, { Self.fill($0, isOrange: false); Self.window($0) }])
    }

    private static func fill(_ context: CGContext, isOrange: Bool) {
        context.setFillColor(isOrange ? CGColor(red: 1, green: 0.6, blue: 0.1, alpha: 1) : CGColor(red: 0.1, green: 0.4, blue: 0.5, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 640, height: 360))
    }

    private static func window(_ context: CGContext) {
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 180, y: 100, width: 280, height: 160))
    }

    /// A recording of four seconds, in which a window comes, goes, and comes again.
    func filmOfAWindow(_ path: String) async throws {
        let without = { Self.fill($0, isOrange: false) }, with = { (context: CGContext) in Self.fill(context, isOrange: false); Self.window(context) }
        try await film(path, width: 640, height: 360, seconds: [without, with, without, with])
    }

    /// A recording of a made-up shop, in which a payment fails and nothing is left of the message.
    func filmOfAShop(_ path: String) async throws {
        let pages = [ShopPage.Step.cart, .card, .paying, .declined, .card].compactMap { step -> CGImage? in ImageRenderer(content: ShopPage(step: step)).cgImage }
        guard pages.count == 5 else { throw CocoaError(.fileWriteUnknown) }
        try await film(path, width: 1280, height: 800, seconds: pages.map { page in { $0.draw(page, in: CGRect(x: 0, y: 0, width: 1280, height: 800)) } })
    }

    /// - Parameter seconds: draws each second of it.
    private func film(_ path: String, width: Int, height: Int, seconds: [(CGContext) -> Void]) async throws {
        let writer = try AVAssetWriter(outputURL: URL(fileURLWithPath: path), fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height])
        let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? CocoaError(.fileWriteUnknown) }
        writer.startSession(atSourceTime: .zero)
        for number in 0..<seconds.count * 10 {
            var made: CVPixelBuffer?
            CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, [kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &made)
            guard let frame = made else { throw CocoaError(.fileWriteUnknown) }
            CVPixelBufferLockBaseAddress(frame, [])
            if let context = CGContext(
                data: CVPixelBufferGetBaseAddress(frame), width: width, height: height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(frame),
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) { seconds[number / 10](context) }
            CVPixelBufferUnlockBaseAddress(frame, [])
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            frames.append(frame, withPresentationTime: CMTime(value: CMTimeValue(number), timescale: 10))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    /// A list of made-up orders, much taller than a screen.
    func makeTall(_ name: String) throws -> String {
        let width = 1000, height = 6000, path = desktop + "/" + name
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        NSColor.white.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        let look: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 26), .foregroundColor: NSColor.black]
        for (number, top) in zip(1..., stride(from: 20, to: height - 40, by: 60)) {
            // Counted from the bottom here.
            let y = CGFloat(height - top - 40)
            for (x, text) in [(40.0, "Order \(1000 + number)"), (320, ["Teapot, green", "Two cups", "Sugar bowl"][number % 3]), (700, "$\(12 + number * 7 % 40).00")] { (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: look) }
            NSColor.lightGray.setFill()
            NSRect(x: 40, y: y - 8, width: 920, height: 1).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        return path
    }

    /// A pack as somebody could have made it, without its recording when that can't be written.
    func makePack() async throws -> String {
        let pack = try pond.startPack("Checkout bug")
        func add(_ path: String, minutes: Double, note: String?) throws {
            try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: (minutes - 10) * 60)], ofItemAtPath: path)
            let new = try pond.add(path, toPack: pack)
            if let note { try pond.setNote(note, at: new + ".txt", was: nil) }
        }
        try add(try make("Screenshot 1.png", color: .systemTeal), minutes: 0, note: "The total sits on top of the Pay button.")
        let recording = desktop + "/Screen Recording 1.mov"
        try await film(recording)
        try add(recording, minutes: 1, note: "Pay now spins and never finishes.")
        let note = try pond.addNote("Only happens with a saved card. Chrome, 1280 wide.", toPack: pack)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -7 * 60)], ofItemAtPath: note)
        try add(try make("Screenshot 2.png", color: .systemOrange), minutes: 4, note: nil)
        try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -11 * 60)], ofItemAtPath: pack)
        return pack
    }

    func remove() { try? FileManager.default.removeItem(atPath: root) }
}

/// For a sample recording.
private struct ShopPage: View {
    enum Step { case cart, card, paying, declined }
    let step: Step

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Corner Shop").font(.system(size: 34, weight: .bold))
            VStack(alignment: .leading, spacing: 18) {
                Text(step == .cart ? "Your cart" : "Pay by card").font(.system(size: 28, weight: .semibold))
                if step == .cart {
                    line("Teapot, green", "$38.00")
                    line("Two cups", "$14.00")
                } else {
                    field("Card number", "4000 0000 0000 0002")
                    field("Name on the card", "Sam Sample")
                }
                line("Total", "$52.00").fontWeight(.semibold)
                if step == .declined {
                    Text("Your card was declined. Error 402").foregroundStyle(.white).padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Color(red: 0.75, green: 0.2, blue: 0.17), in: .rect(cornerRadius: 8))
                }
                Text(step == .cart ? "Check out" : step == .paying ? "Paying…" : "Pay now").fontWeight(.semibold).foregroundStyle(.white).padding(.horizontal, 28).padding(.vertical, 14)
                    .background(step == .paying ? Color.gray : Color(red: 0.16, green: 0.38, blue: 0.7), in: .rect(cornerRadius: 8))
            }
            .padding(30).frame(width: 720, alignment: .leading).background(.white, in: .rect(cornerRadius: 14))
        }
        .font(.system(size: 20)).foregroundStyle(.black)
        .frame(width: 1280, height: 800).background(Color(red: 0.93, green: 0.92, blue: 0.89))
    }

    private func line(_ what: String, _ price: String) -> some View { HStack { Text(what); Spacer(); Text(price) } }

    private func field(_ name: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.system(size: 16)).foregroundStyle(.gray)
            Text(text).padding(12).frame(maxWidth: .infinity, alignment: .leading).overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.gray) }
        }
    }
}

/// Runs something that takes its time, and keeps the main queue going meanwhile.
private func wait<Value>(for work: @escaping () async -> Value) -> Value {
    var value: Value?
    Task { value = await work() }
    while value == nil { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02)) }
    return value!
}

/// What the unit tests can't see: real extended attributes on a real Mac disk.
enum SelfCheck {
    /// Vision answers on other threads, so the main one waits for it here.
    private static func words(in path: String) -> String? {
        let done = DispatchSemaphore(value: 0), found = Mutex<String?>(nil)
        Task.detached {
            let words = await Reader.words(in: URL(fileURLWithPath: path))
            found.withLock { $0 = words }
            done.signal()
        }
        done.wait()
        return found.withLock { $0 }
    }

    static func run() -> Bool {
        var failed = 0, passed = 0
        func check(_ what: String, _ isTrue: Bool) {
            if isTrue { passed += 1 } else { failed += 1 }
            print(isTrue ? "PASS  \(what)" : "FAIL  \(what)")
        }
        do {
            let box = try Sandbox()
            defer { box.remove() }
            let day = Drying.day
            // Whole seconds: a stamp loses less than a millionth of one when it is written, and these checks ask at the exact second.
            let start = Date(timeIntervalSinceReferenceDate: Date().timeIntervalSinceReferenceDate.rounded())
            let shot = try box.make("Screenshot.png")
            _ = try box.make("holiday.png", isMarked: false)
            let isMarked = { (path: String) in Attribute.isCapture(path) }
            check("finds only the marked picture", try box.pond.found(in: box.desktop, isMarked: isMarked).map(\.path) == [shot])
            let caught = try box.pond.add(shot, now: start)
            check("a stamp is read back as written", abs(FileStamps().stamp(of: caught)!.arrived.timeIntervalSince(start)) < 0.001)
            check("warns on the last day", try box.pond.tend(now: start + 6 * day).warned == ["Screenshot.png"])
            check("the warning is remembered", FileStamps().stamp(of: caught)?.warned != nil)
            check("not dry an hour early", try box.pond.tend(now: start + 7 * day - 3600) == .init())
            let copy = box.desktop + "/copy.png"
            try FileManager.default.copyItem(atPath: caught, toPath: copy)
            check("a copy dragged out is not caught again", try box.pond.found(in: box.desktop, isMarked: isMarked).isEmpty)
            let kept = try box.pond.keep(caught)
            check("a kept one has no stamp, but was here", FileStamps().stamp(of: kept) == nil && FileStamps().wasHere(kept))
            check("a kept one stays", try box.pond.tend(now: start + 99 * day) == .init() && FileManager.default.fileExists(atPath: kept))
            try box.pond.letGo(kept, now: start)
            _ = try box.pond.tend(now: start + 6 * day)
            let sign = try box.make("sign.png", isMarked: false, text: "Payment declined")
            let broken = box.root + "/broken.png"
            try Data("no picture".utf8).write(to: URL(fileURLWithPath: broken))
            check("reads the words in a picture, and says when it can't", Search.matches("payment declined", name: "", text: words(in: sign)) && words(in: broken) == nil)
            let film = box.desktop + "/Screen Recording.mov"
            try Data([1]).write(to: URL(fileURLWithPath: film))
            check("a recording without the note is left alone", try box.pond.found(in: box.desktop, isMarked: isMarked).isEmpty)
            _ = Attribute.write(Data([1]), Attribute.recording, on: film)
            check("finds a recording by its own note", try box.pond.found(in: box.desktop, isMarked: isMarked).map(\.kind) == [.recording])
            check("goes when it is dry", try box.pond.tend(now: start + 7 * day).dried == ["Screenshot.png"])
            // As Finder's Put Back does it.
            try FileManager.default.moveItem(atPath: box.root + "/Bin/Screenshot.png", toPath: caught)
            let later = start + 8 * day
            let isLeft = try box.pond.tend(now: later) == .init()
            check("one put back from the Trash stays, with its days again", try isLeft && box.pond.look(now: later).first { $0.path == caught }?.daysLeft(now: later) == Drying.days)
            try box.pond.discard(caught)
            try checkPins(box, check)
            try checkFixes(box, check)
            try checkPacks(box, check)
            try checkSteps(box, check)
            try checkWords(check)
            try checkQuitting(check)
            try checkUndoing(check)
            try checkAgents(check)
        } catch { check("no error: \(error)", false) }
        print("\(passed) passed, \(failed) failed")
        return failed == 0 && passed == 41
    }

    private static func checkPins(_ box: Sandbox, _ check: (String, Bool) -> Void) throws {
        let shot = try box.pond.add(try box.make("Pinned.png"), now: .now)
        // Longer than the 256 bytes that a stamp needs.
        let pins = (0..<9).map { Pin(x: 0.1 * Double($0), y: 0.5, text: "Note \($0), long enough to be more than a stamp") }
        try box.pond.setPins(pins, on: shot, now: .now)
        let kept = try box.pond.keep(shot)
        let capture = try box.pond.look(now: .now).first { $0.path == kept }
        check("pins follow a picture that is kept", capture?.pins?.list == pins)
        guard let capture else { return }
        let scratch = Scratch(folder: box.root + "/Marked")
        let marked = wait { await scratch.marked(capture) }
        check("the marked copy knows the picture's size", marked?.width == 240 && marked?.height == 168 && marked.map { FileManager.default.fileExists(atPath: $0.path) } == true)
        check("pinning leaves the picture as it was", Marks.size(of: capture.url).map { $0 == (240, 168) } ?? false && FileStamps().wasHere(kept))
        let hold = FileHold(kept)
        let back = try box.pond.letGo(kept, now: .now)
        // macOS names its temporary folder in two ways.
        check("an open picture is found where it went, by Puddle's own name for it", hold?.path.map(box.pond.own) == back && hold?.path.map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path } == URL(fileURLWithPath: back).resolvingSymlinksInPath().path)
        try box.pond.setPins([], on: back, now: .now)
        wait { await scratch.forget(allBut: []) }
        check("the marked copy goes with its picture", try box.pond.look(now: .now).allSatisfy { $0.pins == nil } && marked.map { !FileManager.default.fileExists(atPath: $0.path) } ?? false)
        try box.pond.discard(back)
    }

    private static func checkFixes(_ box: Sandbox, _ check: (String, Bool) -> Void) throws {
        let before = try box.pond.add(try box.make("Wrong.png"), now: .now)
        let after = try box.pond.addFix(try box.make("Fixed.png", isMarked: false), for: before, note: "It fits now", now: .now)
        let kept = try box.pond.keep(before)
        let fix = Fix.waiting(in: try box.pond.look(now: .now)).first
        check("a fix finds its picture after that moved", fix?.before.path == kept && fix?.after.path == after && fix?.note == "It fits now")
        guard let fix else { return }
        try box.pond.answer(fix, .looksRight)
        let there = try box.pond.look(now: .now)
        check("what looks right is kept", there.filter(\.isKept).count == 2 && Fix.all(in: there).first?.verdict == .looksRight)
        check("an answered fix doesn't wait", Fix.waiting(in: there).isEmpty)
        for capture in there where capture.isKept { try box.pond.discard(capture.path) }
    }

    /// A folder that can't be read once must not cost the words of everything in it.
    private static func checkWords(_ check: (String, Bool) -> Void) throws {
        let box = try Sandbox()
        defer { box.remove() }
        let pack = try box.pond.startPack("Closed")
        let inPack = try box.pond.add(try box.make("One.png", text: "Payment declined"), toPack: pack)
        let kept = try box.pond.keep(try box.make("Two.png", text: "Payment declined"))
        let keeper = Keeper(pond: box.pond, source: box.desktop), file = URL(fileURLWithPath: box.root + "/words.json")
        func round(_ reader: Reader, now: Date = .now) -> (isWhole: Bool, words: [String: String]) {
            wait {
                let look = await keeper.look(turnedOn: nil, isPaused: false, collecting: nil)
                return (look.isWhole, await reader.read(look.captures, isWhole: look.isWhole, now: now) ?? [:])
            }
        }
        func saved() -> Int { (((try? JSONSerialization.jsonObject(with: Data(contentsOf: file))) as? [String: Any])?["entries"] as? [Any])?.count ?? 0 }
        // The first one fails once. That must not be kept as a picture without words.
        let tries = Mutex(0)
        let reader = Reader(file: file) { picture in
            if tries.withLock({ $0 += 1; return $0 == 1 }) { return nil }
            return await Reader.words(in: picture)
        }
        let first = round(reader), isLeftOut = first.words.count == 2 && first.words.values.count { $0.isEmpty } == 1 && saved() == 1
        let tooSoon = round(reader).words == first.words && tries.withLock { $0 } == 2
        let second = round(reader, now: Date.now + 61)
        check("reads what is kept and what is in packs, also one that failed at first", isLeftOut && tooSoon && second.words.values.allSatisfy { !$0.isEmpty } && saved() == 2)
        for (folder, name) in [(box.pond.kept, "Kept"), (pack, "a pack")] {
            chmod(folder, 0)
            let look = round(reader)
            chmod(folder, 0o755)
            check("no words are forgotten while \(name) can't be read", !look.isWhole && saved() == 2)
        }
        try box.pond.discard(kept)
        check("the words of one that is gone are forgotten", Array(round(reader).words.keys) == [inPack] && saved() == 1)
    }

    /// Neither waits for a task, because none runs any more once the app quits.
    private static func checkQuitting(_ check: (String, Bool) -> Void) throws {
        guard let settings = UserDefaults(suiteName: "dev.btran.puddle.check") else { return }
        let box = try Sandbox()
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.check") }
        let shot = try box.pond.add(try box.make("Shot.png"), now: .now), pack = try box.pond.startPack("Bug")
        let state = AppState(pond: box.pond, settings: settings, notices: nil, scratch: Scratch(folder: box.root + "/Scratch"), source: box.desktop)
        guard let capture = try box.pond.look(now: .now).first(where: { $0.path == shot }) else { return }
        let board = PinBoard(capture, state: state)
        board.add(x: 0.5, y: 0.5)
        if let pin = board.chosen { board.write("Typed just now", for: pin) }
        board.saveNow()
        check("a pinned note is saved when Puddle quits", try box.pond.look(now: .now).first { $0.path == shot }?.pins?.list.map(\.text) == ["Typed just now"])
        let note = pack + "/Note.txt"
        state.setNote("First", at: note, was: nil)
        state.setNote("First and second", at: note, was: "First")
        state.saveBeforeQuitting()
        check("a note in a pack is saved when Puddle quits", (try? String(contentsOfFile: note, encoding: .utf8)) == "First and second")
    }

    private static func checkUndoing(_ check: (String, Bool) -> Void) throws {
        guard let settings = UserDefaults(suiteName: "dev.btran.puddle.undo") else { return }
        let box = try Sandbox()
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.undo") }
        let shot = try box.pond.add(try box.make("Shot.png"), now: Date(timeIntervalSinceNow: -5 * Drying.day)), before = FileStamps().stamp(of: shot)
        let move = try box.pond.moving(shot) { try $0.keep($1) }
        check("taking back Keep brings the days back", try box.pond.undo(move) == shot && before != nil && FileStamps().stamp(of: shot) == before)
        let state = AppState(pond: box.pond, settings: settings, notices: nil, scratch: Scratch(folder: box.root + "/Scratch"), source: box.desktop)
        state.showSample(try box.pond.look(now: .now), words: [:])
        guard let capture = state.look.captures.first else { return }
        state.discard(capture)
        let isHidden = state.look.captures.isEmpty && FileManager.default.fileExists(atPath: shot)
        state.undo()
        check("one on its way to the Trash comes back", isHidden && state.look.captures == [capture] && FileManager.default.fileExists(atPath: shot))
        state.discard(capture)
        state.saveBeforeQuitting()
        check("and goes there when Puddle quits", !FileManager.default.fileExists(atPath: shot) && FileManager.default.fileExists(atPath: box.root + "/Bin/Shot.png"))
    }

    /// The question about one project stays open here, and the other project still gets its answer.
    private static func checkAgents(_ check: (String, Bool) -> Void) throws {
        guard let settings = UserDefaults(suiteName: "dev.btran.puddle.agents") else { return }
        let box = try Sandbox(), mail = Mailbox(folder: box.root + "/Desk")
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.agents") }
        settings.set(["/known"], forKey: "allowedProjects")
        let shot = try box.pond.keep(try box.make("Shot.png")), asked = Mutex<[String]>([]), isOpen = Mutex(true)
        let state = AppState(pond: box.pond, settings: settings, notices: nil, scratch: Scratch(folder: box.root + "/Scratch"), source: box.desktop)
        let agents = AgentDesk(state: state, settings: settings, box: mail) { project in
            asked.withLock { $0.append(project) }
            while isOpen.withLock({ $0 }) { try? await Task.sleep(for: .milliseconds(20)) }
            return true
        }
        agents.openBox()
        let answers = Mutex<[String: [String]]>([:])
        func send(_ project: String) {
            // As the command does it, which waits on a thread of its own.
            Thread.detachNewThread {
                let answer = try? mail.ask(.init(project: project, call: .latest(.any)), answeredWithin: 20)
                answers.withLock { $0[project] = answer?.lines ?? [] }
            }
        }
        func wait(_ isDone: () -> Bool) {
            let end = Date(timeIntervalSinceNow: 20)
            while !isDone(), Date.now < end { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.02)) }
        }
        send("/new")
        wait { asked.withLock { !$0.isEmpty } }
        send("/known")
        wait { answers.withLock { $0["/known"] != nil } }
        let during = answers.withLock { $0 }
        isOpen.withLock { $0 = false }
        wait { answers.withLock { $0.count == 2 } }
        check("an agent gets its answer while Puddle asks about another", during == ["/known": [shot]] && answers.withLock { $0["/new"] } == [shot] && asked.withLock { $0 } == ["/new"])
    }

    private static func checkSteps(_ box: Sandbox, _ check: (String, Bool) -> Void) throws {
        let film = box.desktop + "/Window.mov"
        try wait { () -> Result<Void, any Error> in do { return .success(try await box.filmOfAWindow(film)) } catch { return .failure(error) } }.get()
        let path = try box.pond.add(film, now: .now), scratch = Scratch(folder: box.root + "/Steps")
        guard let recording = try box.pond.look(now: .now).first(where: { $0.path == path }) else { return }
        let steps = wait { await scratch.steps(of: recording) }
        check("a recording has a still for each change, also back to what was there", steps.count == 4 && zip(steps, 0...).allSatisfy { Int($0.seconds) == $1 })
        let kept = try box.pond.keep(path)
        let there = try box.pond.look(now: .now)
        wait { await scratch.forget(allBut: there) }
        let again = wait { () -> [Still] in if let moved = there.first(where: { $0.path == kept }) { await scratch.steps(of: moved) } else { [] } }
        check("its stills stay where they are when it is kept", !steps.isEmpty && again == steps && steps.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
        try box.pond.discard(kept)
        wait { await scratch.forget(allBut: []) }
        check("and go when it goes", steps.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }

    private static func checkPacks(_ box: Sandbox, _ check: (String, Bool) -> Void) throws {
        let path = try wait { () -> Result<String, any Error> in do { return .success(try await box.makePack()) } catch { return .failure(error) } }.get()
        let pack = try box.pond.lookAtPacks()[0]
        check("a pack is in the order things were made", pack.items.map { ($0.id as NSString).lastPathComponent } == ["Screenshot 1.png", "Screen Recording 1.mov", "Note.txt", "Screenshot 2.png"])
        check("what is in a pack was here, and has no stamp", pack.captures.allSatisfy { FileStamps().wasHere($0.path) && FileStamps().stamp(of: $0.path) == nil })
        try box.pond.setNote("Changed", at: path + "/Note.txt", was: "Only happens with a saved card. Chrome, 1280 wide.")
        check("a changed note keeps its place", try box.pond.lookAtPacks()[0].items.map(\.id) == pack.items.map(\.id))
        let scratch = Scratch(folder: box.root + "/Scratch")
        let stills = wait { await scratch.stills(of: pack.captures) }
        let found = stills.values.first ?? []
        check("stills show each part of a recording", found.count == 3 && zip(found, 0...).allSatisfy { Int($0.seconds) == $1 })
        let report = wait { () -> PDFDocument? in
            guard let file = try? await scratch.report(named: pack.name), await PackReport.write(pack, stills: stills, to: file) else { return nil }
            return PDFDocument(url: file)
        }
        let long = try box.pond.startPack("Orders")
        try box.pond.add(try box.makeTall("All orders.png"), toPack: long)
        let tall = wait { () -> PDFDocument? in
            guard let orders = try? box.pond.lookAtPacks().first(where: { $0.path == long }), let file = try? await scratch.report(named: "Orders"), await PackReport.write(orders, stills: [:], to: file) else { return nil }
            return PDFDocument(url: file)
        }
        let isCut = tall.map { $0.pageCount == 6 && ["Part 1 of 11", "Part 11 of 11"].allSatisfy(($0.string ?? "").contains) } ?? false
        check("a report holds the notes, and a tall picture in parts", isCut && report.map { $0.pageCount > 0 && ["Checkout bug", "never finishes", "saved card", "At 0:01"].allSatisfy(($0.string ?? "").contains) } ?? false)
        wait { await scratch.forget(allBut: []) }
        check("the tabs open at one height, with their pictures", Picture.tabs(to: nil))
        check("stills go with their recording", found.allSatisfy { !FileManager.default.fileExists(atPath: $0.path) })
    }
}

/// A picture of the window with made-up captures, without showing it.
enum Picture {
    enum Packs { case none, list, inside }

    /// The window for pinning notes, with a picture of Puddle's own window in it.
    static func pins(to path: String, isDark: Bool, undo: Bool = false) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let box = try? Sandbox(), let settings = UserDefaults(suiteName: "dev.btran.puddle.picture") else { return false }
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.picture") }
        let inside = box.pond.captures + "/Checkout error.png"
        guard take(to: inside, isDark: false, isNew: false, isEmpty: false, packs: .none, query: "") else { return false }
        let notes = [(0.78, 0.63, "This button is cut off in a narrow window."), (0.3, 0.12, "Say what happened here, not only that something did.")]
        guard (try? box.pond.setPins(notes.map { Pin(x: $0.0, y: $0.1, text: $0.2) }, on: inside, now: .now)) != nil,
            let capture = try? box.pond.look(now: .now).first, let size = Marks.size(of: capture.url)
        else { return false }
        let state = AppState(pond: box.pond, settings: settings, notices: nil)
        print(wait { await state.pinText(of: capture) })
        let board = PinBoard(capture, state: state, image: Marks.small(capture.url, side: 2000))
        if undo, let last = board.pins.last { board.remove(last.id) }
        return draw(PinView(board: board), size: PinWindows.size(for: size, on: NSSize(width: 1440, height: 900)), isDark: isDark, to: path)
    }

    /// The window for comparing, with Puddle's own window as the picture: light before, and dark after. Both have the same size, or they would be shown side by side.
    static func compare(to path: String, isDark: Bool, results: Bool = false) -> Bool {
        guard let box = try? Sandbox() else { return false }
        defer { box.remove() }
        let before = box.pond.captures + "/Too bright at night.png", proof = box.desktop + "/fixed.png"
        guard take(to: before, isDark: false, isNew: false, isEmpty: false, packs: .none, query: ""), take(to: proof, isDark: true, isNew: false, isEmpty: false, packs: .none, query: ""),
            (try? box.pond.addFix(proof, for: before, note: "The window follows dark mode now.", now: .now)) != nil,
            let fix = (try? box.pond.look(now: .now)).flatMap({ Fix.all(in: $0).first })
        else { return false }
        print(fix.lines().joined(separator: "\n"))
        let old = Marks.small(fix.before.url, side: 2000), new = Marks.small(fix.after.url, side: 2000)
        return draw(CompareView(fix: fix, before: old, after: new, answer: { _ in nil }, said: results ? .init(text: "Both pictures are kept.") : nil), size: CompareWindows.size(for: new, on: NSSize(width: 1440, height: 900)), isDark: isDark, to: path)
    }

    /// The window with the stills of a made-up recording.
    static func stills(to path: String, isDark: Bool) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let box = try? Sandbox() else { return false }
        defer { box.remove() }
        let film = box.pond.captures + "/Screen Recording 2026-12-27 at 10.15.30.mov", scratch = Scratch(folder: box.root + "/Scratch")
        guard wait(for: { (try? await box.filmOfAShop(film)) != nil }), let recording = try? box.pond.look(now: .now).first else { return false }
        let steps = wait { await scratch.steps(of: recording) }
        print(recording.stepText(steps))
        return draw(StillsView(board: StillsBoard(recording, stills: steps), scratch: scratch), size: StillsWindows.size, isDark: isDark, to: path)
    }

    /// About Puddle for the app that this is run from.
    static func about(to path: String, isDark: Bool) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        return draw(AboutView(build: .current, place: (Bundle.main.bundlePath as NSString).abbreviatingWithTildeInPath), size: nil, isDark: isDark, to: path)
    }

    /// The icon in the menu bar with each of its signs, three times as large.
    static func menuBar(to path: String, isDark: Bool) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let kinds: [(String, Detour?)] = [("As usual", nil), ("Paused", .paused), ("macOS blocks the folder", .blocked), ("Collecting in a pack", .collecting)]
        let icons = HStack(alignment: .top, spacing: 28) {
            ForEach(kinds, id: \.0) { words, detour in
                let image = MenuBarFrog.image(water: 0.7, detour: detour)
                VStack(spacing: 10) {
                    Image(nsImage: image).renderingMode(.template).resizable().frame(width: image.size.width * 3, height: image.size.height * 3)
                    Image(nsImage: image).renderingMode(.template)
                    Text(words).font(.callout)
                }
                .frame(width: 160)
            }
        }
        .padding(24)
        return draw(icons, size: nil, isDark: isDark, to: path)
    }

    /// The made-up recording itself, to try things with.
    static func film(to path: String) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard !FileManager.default.fileExists(atPath: path), let box = try? Sandbox() else { return false }
        defer { box.remove() }
        return wait { (try? await box.filmOfAShop(path)) != nil }
    }

    /// The PDF of a made-up pack.
    /// - Parameter hasTall: with a picture that is much taller than a page.
    static func report(to path: String, hasTall: Bool) -> Bool {
        guard let box = try? Sandbox() else { return false }
        defer { box.remove() }
        return wait {
            guard let folder = try? await box.makePack() else { return false }
            if hasTall, (try? box.pond.add(box.makeTall("All orders.png"), toPack: folder)) == nil { return false }
            guard let pack = try? box.pond.lookAtPacks().first else { return false }
            let stills = await Scratch(folder: box.root + "/Scratch").stills(of: pack.captures)
            print(pack.text(stills: stills))
            return await PackReport.write(pack, stills: stills, to: URL(fileURLWithPath: path))
        }
    }

    static func take(to path: String, isDark: Bool, isNew: Bool, isEmpty: Bool, update: Bool = false, latest: Bool = false, recording: Bool = false, results: Bool = false, undo: Bool = false, packs: Packs, query: String) -> Bool {
        if update { Updates.shared.pretend("0.2.0") }
        if latest { Updates.shared.pretend(.latest("0.2.0")) }
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let box = try? Sandbox(), let settings = UserDefaults(suiteName: "dev.btran.puddle.picture") else { return false }
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.picture") }
        let samples: [(String, Double, NSColor)] = [
            ("Screenshot 2026-12-27 at 10.15.30.png", 0, .systemTeal), ("Checkout error with a rather long name that has to be shortened.png", 2.2, .systemOrange),
            ("Screenshot 2026-12-22 at 18.40.02.png", 4.5, .systemIndigo), ("Screenshot 2026-12-20 at 09.12.44.png", 6.2, .systemPink),
        ]
        // Somebody new has nothing in the puddle yet.
        for (name, age, color) in isNew || isEmpty ? [] : samples {
            var made = box.desktop + "/Screen Recording 2026-12-27 at 10.15.30.mov"
            if recording, age == 0 { guard wait(for: { (try? await box.filmOfAShop(made)) != nil }) else { return false } } else {
                guard let picture = try? box.make(name, color: color) else { return false }
                made = picture
            }
            try? FileManager.default.setAttributes([.creationDate: Date(timeIntervalSinceNow: -age * Drying.day)], ofItemAtPath: made)
            _ = try? box.pond.add(made, now: Date(timeIntervalSinceNow: -age * Drying.day))
        }
        if !isNew { settings.set(Date.now, forKey: "turnedOn"); settings.set(true, forKey: "paused") }
        let state = AppState(pond: box.pond, settings: settings, notices: nil)
        // Never looks at the real folder that captures are saved in.
        if packs != .none { _ = try? wait { () -> Result<String, any Error> in do { return .success(try await box.makePack()) } catch { return .failure(error) } }.get() }
        let shownPacks = (try? box.pond.lookAtPacks()) ?? []
        let captures = ((try? box.pond.look(now: .now)) ?? []) + shownPacks.flatMap(\.captures)
        state.showSample(captures, packs: shownPacks, words: Dictionary(uniqueKeysWithValues: captures.map { ($0.path, $0.hasDefaultName ? "Settings" : "Checkout\nPayment declined. Try another card.") }))
        if results, let first = state.look.captures.first {
            Task { await state.showCopied(first, seconds: 60) }
            state.tellProblem("Could not copy “Checkout error.png”. Puddle can't read the file.")
        }
        if undo, let one = state.look.captures.dropFirst().first { state.discard(one) }
        return draw(PanelView(state: state, query: query, tab: packs == .none ? .puddle : .packs, openedPack: packs == .inside ? shownPacks.first?.path : nil), size: nil, isDark: isDark, to: path)
    }

    /// What somebody sees when they go through the tabs: each one right after the click, and a second later.
    /// - Returns: whether the window kept its height and no picture was missing. Prints what it saw.
    static func tabs(to path: String?, isDark: Bool = false) -> Bool {
        NSApplication.shared.setActivationPolicy(.prohibited)
        guard let box = try? Sandbox(), let settings = UserDefaults(suiteName: "dev.btran.puddle.picture") else { return false }
        defer { box.remove(); settings.removePersistentDomain(forName: "dev.btran.puddle.picture") }
        let colors: [NSColor] = [.systemTeal, .systemOrange, .systemIndigo, .systemPink, .systemGreen]
        for number in 0..<12 {
            guard let made = try? box.make("Order \(number + 1).png", color: colors[number % colors.count]), let new = try? box.pond.add(made, now: Date(timeIntervalSinceNow: Double(-number) * 3600)) else { return false }
            if number > 9 { _ = try? box.pond.keep(new) }
        }
        guard wait(for: { (try? await box.makePack()) != nil }), let packs = try? box.pond.lookAtPacks(), let captures = try? box.pond.look(now: .now) else { return false }
        settings.set(Date.now, forKey: "turnedOn")
        let state = AppState(pond: box.pond, settings: settings, notices: nil)
        state.showSample(captures + packs.flatMap(\.captures), packs: packs, words: [:])
        let host = NSHostingController(rootView: PanelView(state: state).background(Color(nsColor: .windowBackgroundColor)).environment(\.controlActiveState, .key))
        host.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: host)
        window.styleMask = [.borderless]
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        func run(_ seconds: Double) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }
        func shot() -> NSBitmapImageRep? {
            guard let image = host.view.bitmapImageRepForCachingDisplay(in: host.view.bounds) else { return nil }
            host.view.cacheDisplay(in: host.view.bounds, to: image)
            return image
        }
        func find(_ view: NSView) -> NSSegmentedControl? { view as? NSSegmentedControl ?? view.subviews.lazy.compactMap(find).first }
        run(3)
        guard let picker = find(host.view) else { print("no tabs found"); return false }
        var shots: [(String, NSBitmapImageRep)] = [], isSteady = true
        let height = window.frame.height
        for (name, segment) in [("Kept", 1), ("Packs", 2), ("In the puddle", 0)] {
            picker.selectedSegment = segment
            _ = picker.sendAction(picker.action, to: picker.target)
            // One turn, as short as SwiftUI needs to draw the new tab.
            run(0.001)
            host.view.layoutSubtreeIfNeeded()
            guard let first = shot() else { return false }
            let early = window.frame.height
            run(1)
            guard let later = shot() else { return false }
            let isSame = first.size == later.size && first.tiffRepresentation == later.tiffRepresentation
            if !isSame || early != height || window.frame.height != height { isSteady = false }
            if path != nil { print("\(name): \(Int(early)) points high at first, \(Int(window.frame.height)) later, before \(Int(height)). \(isSame ? "Nothing changed after the first look." : "It changed after the first look.")") }
            shots += [("\(name), at once", first), ("\(name), a second later", later)]
        }
        guard let path else { return isSteady }
        let strip = HStack(alignment: .top, spacing: 16) {
            ForEach(shots, id: \.0) { name, image in
                VStack(spacing: 8) {
                    Text(name).font(.headline)
                    Image(decorative: image.cgImage!, scale: CGFloat(image.pixelsWide) / image.size.width).border(.gray)
                }
            }
        }
        .padding(16)
        return draw(strip, size: nil, isDark: isDark, to: path)
    }

    /// - Parameter size: Nothing for as large as it wants to be.
    private static func draw(_ content: some View, size: NSSize?, isDark: Bool, to path: String) -> Bool {
        let view = NSHostingView(rootView: content.background(Color(nsColor: .windowBackgroundColor)).environment(\.controlActiveState, .key))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.contentView = view
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 1))
        window.setContentSize(size ?? view.fittingSize)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 2))
        guard let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return false }
        view.cacheDisplay(in: view.bounds, to: image)
        return (try? image.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))) != nil
    }
}
