import Foundation
import Testing
@testable import PuddleCore

@Suite struct FixTests {
    private func pair(_ world: World) throws -> (before: String, after: String) {
        let before = try world.pond.add(try world.make("wrong.png", in: world.desktop), now: start)
        return (before, try world.pond.addFix(try world.make("fixed.png", in: world.desktop), for: before, note: " It\nfits ", now: start))
    }
    private func fixes(_ world: World) throws -> [Fix] { Fix.all(in: try world.pond.look(now: start) + world.pond.lookAtPacks().flatMap(\.captures)) }

    @Test func staysTiedWhenEitherMoves() throws {
        let world = try World()
        defer { world.remove() }
        let (before, after) = try pair(world)
        #expect(try fixes(world).map(\.note) == ["It fits"] && Fix.waiting(in: try world.pond.look(now: start)).count == 1)
        let pack = try world.pond.startPack("Bug")
        try world.pond.add(before, toPack: pack)
        try world.pond.keep(after)
        #expect(try fixes(world).map(\.before.name) == ["wrong.png"])
        // Without the first picture there is nothing to compare.
        try world.pond.discardFromPack(pack + "/wrong.png")
        #expect(try fixes(world).isEmpty)
    }

    @Test func whatLooksRightIsKept() throws {
        let world = try World()
        defer { world.remove() }
        _ = try pair(world)
        try world.pond.answer(try fixes(world)[0], .notYet)
        #expect(try fixes(world)[0].verdict == .notYet && world.names(world.pond.kept).isEmpty)
        try world.pond.answer(try fixes(world)[0], .looksRight)
        #expect(world.names(world.pond.kept) == ["fixed.png", "wrong.png"])
        #expect(try fixes(world)[0].verdict == .looksRight)
    }

    @Test func aSecondAttemptIsComparedWithTheOriginal() throws {
        let world = try World()
        defer { world.remove() }
        let (before, first) = try pair(world)
        try world.pond.answer(try fixes(world)[0], .notYet)
        let second = try world.pond.addFix(try world.make("again.png", in: world.desktop), for: first, note: nil, now: start)
        let waiting = Fix.waiting(in: try world.pond.look(now: start))
        #expect(waiting.map(\.before.path) == [before] && waiting.map(\.after.path) == [second])
        // Without the original, the attempt is all there is to compare with.
        try world.pond.discard(before)
        let third = try world.pond.addFix(try world.make("third.png", in: world.desktop), for: first, note: nil, now: start)
        #expect(try fixes(world).first { $0.after.path == third }?.before.path == first)
    }

    @Test func anAgentNeverKeepsSomething() throws {
        let world = try World()
        defer { world.remove() }
        let kept = try world.pond.keep(try world.pond.add(try world.make("wrong.png", in: world.desktop), now: start))
        let proof = try world.make("fixed.png", in: world.desktop)
        try world.pond.addFix(proof, for: kept, note: nil, now: start)
        #expect(world.names(world.pond.captures) == ["fixed.png"] && world.names(world.pond.kept) == ["wrong.png"])
        let pack = try world.pond.startPack("Bug")
        let packed = try world.pond.add(kept, toPack: pack)
        try world.pond.addFix(proof, for: packed, note: nil, now: start)
        #expect(world.names(pack) == ["fixed.png", "wrong.png"])
        #expect(throws: Pond.FixProblem.noBefore) { try world.pond.addFix(proof, for: proof, note: nil, now: start) }
        #expect(throws: Pond.FixProblem.noBefore) { try world.pond.addFix(proof, for: kept, note: nil, now: start) }
        #expect(throws: (any Error).self) { try world.pond.addFix(world.make("key.txt", in: world.desktop), for: packed, note: nil, now: start) }
    }

    @Test func aNewerFixTakesTheOldersPlace() {
        let before = Tie()
        func capture(_ name: String, _ tie: Tie, day: Double) -> Capture { Capture(path: "/p/" + name, kind: .screenshot, isKept: false, taken: after(days: day), stamp: nil, tie: tie) }
        let wrong = capture("wrong.png", before, day: 0), first = capture("one.png", Tie(of: before.id), day: 1)
        #expect(Fix.waiting(in: [wrong, first, capture("two.png", Tie(of: before.id), day: 2)]).map(\.after.name) == ["two.png"])
        #expect(Fix.waiting(in: [wrong, first, capture("two.png", Tie(of: before.id, verdict: .notYet), day: 2)]).isEmpty)
        // A fix can be answered by a further one.
        let again = capture("three.png", Tie(of: first.tie!.id), day: 3)
        #expect(Fix.all(in: [wrong, first, again]).map(\.before.name) == ["one.png", "wrong.png"])
    }

    @Test func knowsWhatLinesUp() {
        #expect(Fix.lineUp((1440, 900), (2880, 1800)) && Fix.lineUp((1440, 900), (1440, 910)))
        #expect(!Fix.lineUp((1440, 900), (900, 1440)) && !Fix.lineUp((0, 0), (1, 1)))
    }

    @Test func understandsItsCommands() throws {
        func parse(_ words: [String]) throws -> AgentCall { try AgentCall.parse(words, folder: "/w") }
        #expect(try parse(["add", "b.png", "--after", "/p/a.png"]) == .addFix("/w/b.png", for: "/p/a.png", note: nil))
        #expect(try parse(["add", "b.png", "--after", "/p/a.png", "--note", "It", "fits"]) == .addFix("/w/b.png", for: "/p/a.png", note: "It fits"))
        #expect(try parse(["answer"]) == .answer("") && parse(["answer", "checkout"]) == .answer("checkout"))
        for wrong in [["add", "b.png", "--after"], ["add", "b.png", "--after", "a.png"], ["add", "b.png", "--after", "/a.png", "x"], ["add", "b.png", "--after", "/a.png", "--note"]] {
            #expect(throws: AgentCall.Mistake.usage) { try parse(wrong) }
        }
    }
}
