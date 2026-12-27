import Testing
@testable import PuddleCore

@Suite struct SceneryTests {
    @Test func moreCapturesAreMoreWater() {
        let water = (0...8).map { Scenery(drying: $0, nearlyDry: 0).water }
        #expect(water == water.sorted() && water[0] > 0 && water[6] == 1 && water[8] == 1)
        #expect(Set(water.prefix(7)).count == 7)
    }

    @Test func theFrogFeelsWhatTheWordsSay() {
        #expect(Scenery(drying: 0, nearlyDry: 0).mood == .asleep)
        #expect(Scenery(drying: 3, nearlyDry: 0).mood == .calm)
        #expect(Scenery(drying: 3, nearlyDry: 1).mood == .alert)
    }
}
