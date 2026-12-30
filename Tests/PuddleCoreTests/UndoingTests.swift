import Foundation
import Testing
@testable import PuddleCore

@Suite struct UndoingTests {
    @Test func aKeptOneGoesOnWithTheDaysItHad() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        _ = try world.pond.tend(now: after(days: 6))
        let before = world.notes.stamp(of: shot)
        let move = try world.pond.moving(shot) { try $0.keep($1) }
        #expect(world.names(world.pond.kept) == ["a.png"] && world.notes.stamp(of: move.now) == nil)
        #expect(try world.pond.undo(move) == shot)
        #expect(world.notes.stamp(of: shot) == before && before?.warned != nil)
        #expect(world.names(world.pond.kept).isEmpty)
    }

    @Test func onePutBackIsKeptAgain() throws {
        let world = try World()
        defer { world.remove() }
        let kept = try world.pond.keep(try world.make("a.png", in: world.desktop))
        let move = try world.pond.moving(kept) { try $0.letGo($1, now: start) }
        #expect(try world.pond.undo(move) == kept)
        #expect(world.notes.stamp(of: kept) == nil)
    }

    @Test func oneTakenOutOfAPackFindsItsNoteAgain() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), toPack: pack)
        try world.pond.setNote("Cut off", at: shot + ".txt", was: nil)
        // Without the dates: on Linux, a move counts as a new one.
        func items() throws -> [[String?]] {
            try world.pond.lookAtPacks()[0].items.map { if case .capture(let capture, let note) = $0 { [capture.path, note?.text] } else { [$0.id] } }
        }
        let before = try items()
        let move = try world.pond.moving(shot) { try $0.letGo($1, now: start) }
        try world.pond.undo(move)
        #expect(try items() == before && before == [[shot, "Cut off"]])
    }

    @Test func neverOverAnotherFile() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop, holding: "first"), now: start)
        let move = try world.pond.moving(shot) { try $0.keep($1) }
        try world.make("a.png", in: world.pond.captures, holding: "second")
        let back = try world.pond.undo(move)
        #expect(back == world.pond.captures + "/a 2.png")
        #expect(world.text(shot) == "second" && world.text(back) == "first")
    }

    @Test func staysWhenItsPackIsGone() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), toPack: pack)
        let move = try world.pond.moving(shot) { try $0.letGo($1, now: start) }
        try FileManager.default.moveItem(atPath: pack, toPath: pack + " renamed")
        #expect(throws: Pond.PackProblem.gone) { try world.pond.undo(move) }
        #expect(world.names(world.pond.captures) == ["a.png"])
    }

    @Test func saysWhenTheFileWentElsewhere() throws {
        let world = try World()
        defer { world.remove() }
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), now: start)
        let move = try world.pond.moving(shot) { try $0.keep($1) }
        try FileManager.default.moveItem(atPath: move.now, toPath: world.desktop + "/a.png")
        #expect(throws: Pond.MoveProblem.gone) { try world.pond.undo(move) }
    }

    @Test func aPackWithoutWhatIsOnItsWayToTheTrash() throws {
        let world = try World()
        defer { world.remove() }
        let pack = try world.pond.startPack("Bug")
        let shot = try world.pond.add(try world.make("a.png", in: world.desktop), toPack: pack)
        try world.pond.setNote("Cut off", at: shot + ".txt", was: nil)
        let note = try world.pond.addNote("Steps", toPack: pack)
        let whole = try world.pond.lookAtPacks()[0]
        #expect(whole.without([shot]).items.map(\.id) == [note])
        #expect(whole.without([]) == whole)
    }
}
