import Testing
@testable import PuddleCore

@Suite struct ListRoomTests {
    private func room(_ puddle: Int = 0, lastDay: Int = 0, kept: Int = 0, hasPacks: Bool = false) -> Double {
        ListRoom.height(puddle: puddle, lastDay: lastDay, kept: kept, hasPacks: hasPacks) - ListRoom.search
    }

    // A row is 58 high, a title 24, and 6 are left below. The sums are worked out here, because Linux's compiler
    // gives up on a longer one inside `#expect`.
    @Test func fitsTheLongerList() {
        #expect(room(4) == 238)
        #expect(room(4, kept: 6) == 354)
        #expect(room(6, kept: 4) == 354)
    }

    @Test func hasRoomForTitles() {
        #expect(room(4, lastDay: 1) == 286)
        #expect(room(4, lastDay: 4) == 262)
    }

    @Test func staysWithinBounds() {
        #expect(room() == 120)
        #expect(room(100) == 420)
        #expect(room(1, hasPacks: true) == 420)
    }
}
