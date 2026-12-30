import Foundation
import Testing
@testable import PuddleCore

@Suite struct PackTests {
    /// Root may read everything, so this proves nothing there.
    @Test(.enabled(if: getuid() != 0)) func aPackThatCantBeReadSaysSo() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        #expect(try world.pond.lookAtPacks().map(\.isRead) == [true])
        chmod(pack, 0)
        defer { chmod(pack, 0o755) }
        let found = try world.pond.lookAtPacks()
        #expect(found.map(\.path) == [pack] && found.map(\.isRead) == [false])
    }

    @Test func aNameFitsAnyDisk() {
        #expect(Pack.folderName("  Checkout bug ") == "Checkout bug")
        #expect(Pack.folderName("a/b:c\nd") == "a-b-c-d")
        #expect(Pack.folderName("..hidden") == "hidden")
        #expect(Pack.folderName("../../etc") == "-..-etc")
        #expect(Pack.folderName(String(repeating: "a", count: 300))?.count == 60)
        for nothing in ["", "  ", "...", "/"] { #expect(Pack.folderName(nothing) == nil, "\(nothing)") }
    }

    @Test func aSecondPackGetsANumber() throws {
        let world = try World()
        defer { world.remove() }
        #expect(try world.pond.startPack("v1.2").hasSuffix("/Packs/v1.2"))
        #expect(try world.pond.startPack("v1.2").hasSuffix("/Packs/v1.2 2"))
        #expect(try world.pond.lookAtPacks().map(\.name).sorted() == ["v1.2", "v1.2 2"])
        #expect(throws: Pond.PackProblem.noName) { try world.pond.startPack(" / ") }
    }

    @Test func whatIsInAPackNeverDries() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let caught = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        let new = try world.pond.add(caught, toPack: pack)
        // One that somebody dragged there in Finder still has its stamp.
        _ = world.notes.set(Stamp(arrived: start, warned: start), on: try world.make("b.png", in: pack))
        #expect(try world.pond.lookAtPacks()[0].captures.map(\.name) == ["a.png", "b.png"])
        #expect(world.notes.stamp(of: pack + "/b.png") == nil)
        #expect(try world.pond.tend(now: after(days: 99)) == .init())
        #expect(try world.pond.look(now: start).isEmpty)
        // Back in the puddle it has its full time again.
        try world.pond.letGo(new, now: after(days: 50))
        #expect(try world.pond.look(now: after(days: 50)).first?.daysLeft(now: after(days: 50)) == 7)
    }

    @Test func aPackIsNeverCaughtFrom() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        try world.make("a.png", in: pack)
        #expect(try world.pond.found(in: pack) { _ in true }.isEmpty)
    }

    @Test func aNoteBelongsToItsCapture() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let shot = try world.make("a.png", in: pack)
        try world.pond.setNote(" Overlaps \n", at: shot + ".txt", was: nil)
        try world.pond.addNote("Only in Chrome", toPack: pack)
        try world.make("server.log", in: pack)
        let found = try world.pond.lookAtPacks()[0]
        #expect(found.items.count == 2 && found.noteCount == 1 && found.others == ["server.log"])
        #expect(found.items.contains { if case .capture(_, let note) = $0 { note?.text == "Overlaps" } else { false } })
        #expect(found.summary == "1 capture, 1 note, 1 other file")
        // Without its capture it stands alone, so nothing that was written gets lost.
        try world.pond.letGo(shot, now: start)
        #expect(try world.pond.lookAtPacks()[0].noteCount == 2)
    }

    @Test func aNoteChangedElsewhereStays() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let note = try world.pond.addNote("one", toPack: pack)
        try world.pond.setNote("two", at: note, was: "one")
        #expect(world.text(note) == "two")
        #expect(throws: Pond.PackProblem.noteChanged) { try world.pond.setNote("three", at: note, was: "one") }
        #expect(throws: Pond.PackProblem.noteChanged) { try world.pond.setNote("three", at: note, was: nil) }
        #expect(world.text(note) == "two")
        // An empty one goes, but to the Trash.
        try world.pond.setNote(" ", at: note, was: "two")
        #expect(world.names(pack).isEmpty && world.names(world.bin) == ["Note.txt"])
    }

    @Test func throwingAwayGoesToTheTrash() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let shot = try world.make("a.png", in: pack)
        try world.pond.setNote("n", at: shot + ".txt", was: nil)
        try world.pond.discardFromPack(shot)
        #expect(world.names(world.bin) == ["a.png", "a.png.txt"])
        try world.pond.discardPack(pack)
        #expect(world.names(world.bin).contains("Bug"))
        #expect(throws: Pond.PackProblem.gone) { try world.pond.discardPack(world.pond.captures) }
        #expect(throws: Pond.PackProblem.gone) { try world.pond.add(shot, toPack: pack) }
    }

    @Test func anAgentAddsACopyWithANote() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug"), proof = try world.make("fixed.png", in: world.desktop)
        try world.pond.addCopy(of: proof, toPack: pack, note: "After the fix")
        #expect(world.names(pack) == ["fixed.png", "fixed.png.txt"] && world.text(proof) == "x")
        #expect(throws: (any Error).self) { try world.pond.addCopy(of: world.make("key.txt", in: world.desktop), toPack: pack, note: nil) }
    }

    @Test func readsAsText() {
        let shot = Capture(path: "/p/Bug/a.png", kind: .screenshot, isKept: false, taken: start, stamp: nil, pack: "Bug")
        let film = Capture(path: "/p/Bug/b.mov", kind: .recording, isKept: false, taken: start + 60, stamp: nil, pack: "Bug")
        let pack = Pack(path: "/p/Bug", started: start, items: [
            .capture(shot, note: .init(path: "/p/Bug/a.png.txt", text: "Overlaps", made: start)), .capture(film, note: nil),
            .note(.init(path: "/p/Bug/Note.txt", text: "Only in Chrome", made: start + 120)),
        ])
        #expect(pack.text(stills: ["/p/Bug/b.mov": [Still(path: "/t/1.jpg", seconds: 69.7)]], timeZone: .gmt) == """
            # Bug
            2 captures, 1 note. Folder: /p/Bug

            ## 2027-01-15 08:00:00 Screenshot
            Overlaps
            File: /p/Bug/a.png

            ## 2027-01-15 08:01:00 Recording
            File: /p/Bug/b.mov
            Still at 1:09: /t/1.jpg

            ## 2027-01-15 08:02:00 Note
            Only in Chrome
            """)
    }

    @Test func agentsFindAPack() throws {
        func pack(_ name: String, day: Double) -> Pack { Pack(path: "/p/" + name, started: after(days: day), items: []) }
        let all = [pack("Checkout bug", day: 1), pack("Sign-up", day: 2)]
        #expect(AgentCall.pick("", from: all, collecting: nil)?.name == "Sign-up")
        #expect(AgentCall.pick("", from: all, collecting: "/p/Checkout bug")?.name == "Checkout bug")
        #expect(AgentCall.pick("checkout", from: all, collecting: nil)?.name == "Checkout bug")
        #expect(AgentCall.pick("invoice", from: all, collecting: nil) == nil)
        func parse(_ words: [String]) throws -> AgentCall { try AgentCall.parse(words, folder: "/w") }
        #expect(try parse(["pack"]) == .pack("") && parse(["pack", "checkout", "bug"]) == .pack("checkout bug"))
        #expect(try parse(["add", "a.png", "--pack"]) == .addToPack("/w/a.png", note: nil))
        #expect(try parse(["add", "a.png", "--pack", "--note", "It", "works"]) == .addToPack("/w/a.png", note: "It works"))
        for wrong in [["add", "a.png", "--note", "x"], ["add", "a.png", "--pack", "--note"], ["add", "a.png", "--pack", "Bug"]] {
            #expect(throws: AgentCall.Mistake.usage) { try parse(wrong) }
        }
    }
}

@Suite struct StillTests {
    private func look(_ changed: Int) -> [UInt8] { (0..<1000).map { $0 < changed ? 255 : 0 } }

    @Test func picksWhatLooksDifferent() {
        // A cursor blinks, a dialog comes, and it goes again.
        #expect(Still.choose([look(0), look(1), look(0), look(300), look(301), look(0)]) == [0, 4])
        #expect(Still.choose([look(0), look(0)]) == [0])
        #expect(Still.choose((0..<20).map { look($0 * 50) }).count == Still.most)
        #expect(Still.choose([]).isEmpty)
    }

    @Test func aStepForEachChange() {
        // A dialog comes, goes, and comes again. For a pack, two of these are enough.
        let dialog = [look(0), look(1), look(300), look(300), look(0), look(0), look(301)]
        #expect(Still.steps(dialog) == [0, 2, 4, 6])
        #expect(Still.choose(dialog).count == 2)
        #expect(Still.steps([look(0), look(0), look(2)]) == [0])
        #expect(Still.steps([]).isEmpty)
    }

    @Test func aStepWaitsForAnAnimationButNotForAMovie() {
        #expect(Still.steps([look(0), look(100), look(300), look(300)]) == [0, 2])
        // There only for a moment, such as a message that goes by itself.
        #expect(Still.steps([look(0), look(300), look(0)]) == [0, 1, 2])
        #expect(Still.steps((0..<10).map { look($0 * 50) }) == [0, 3, 6, 9])
    }

    @Test func withTooManyStepsTheLargestStay() {
        let looks = [look(0), look(0), look(10), look(10), look(500), look(500), look(520), look(520), look(100), look(100)]
        #expect(Still.steps(looks) == [0, 2, 4, 6, 8])
        #expect(Still.steps(looks, most: 3) == [0, 4, 8])
        #expect(Still.steps((0..<120).map { look($0 % 4 < 2 ? 0 : 500) }).count == Still.mostSteps)
    }

    @Test func tellsAgentsWhatTheStepsAre() {
        let recording = Capture(path: "/p/a.mov", kind: .recording, isKept: false, taken: start, stamp: nil)
        let two = [Still(path: "/t/0.jpg", seconds: 0), Still(path: "/t/61000.jpg", seconds: 61)]
        #expect(recording.stepText(two) == "Recording: /p/a.mov\nStill at 0:00: /t/0.jpg\nStill at 1:01: /t/61000.jpg")
        #expect(recording.stepText([two[0]]).hasSuffix("Nothing else changed enough to see."))
        #expect(recording.stepText([two[0]], isAll: false).hasSuffix("/t/0.jpg"))
        #expect(recording.stepText(Array(repeating: two[0], count: Still.mostSteps)).hasSuffix("There may be more."))
    }

    @Test func looksOftenButNotTooOften() {
        #expect(Still.moments(duration: 2) == [0, 0.5, 1, 1.5])
        #expect(Still.moments(duration: 0.2) == [0])
        #expect(Still.moments(duration: 7200).count == 60 && Still.moments(duration: 7200).last! < 7200)
        #expect(Still.moments(duration: 60, most: Still.mostStepMoments).count == 120)
        #expect(Still.moments(duration: 0).isEmpty && Still.moments(duration: .nan).isEmpty)
        #expect(Still.clock(9.9) == "0:09" && Still.clock(75) == "1:15")
    }
}
