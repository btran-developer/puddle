import Testing
@testable import PuddleCore

@Suite struct ListRoomTests {
    private func room(_ puddle: Int = 0, lastDay: Int = 0, kept: Int = 0, hasPacks: Bool = false) -> Double {
        ListRoom.height(puddle: puddle, lastDay: lastDay, kept: kept, hasPacks: hasPacks) - ListRoom.search
    }

    @Test func fitsTheLongerList() {
        #expect(room(4) == 4 * 58 + 6)
        #expect(room(4, kept: 6) == 6 * 58 + 6)
        #expect(room(6, kept: 4) == 6 * 58 + 6)
    }

    @Test func hasRoomForTitles() {
        #expect(room(4, lastDay: 1) == 4 * 58 + 2 * 24 + 6)
        #expect(room(4, lastDay: 4) == 4 * 58 + 24 + 6)
    }

    @Test func staysWithinBounds() {
        #expect(room() == 120)
        #expect(room(100) == 420)
        #expect(room(1, hasPacks: true) == 420)
    }
}
