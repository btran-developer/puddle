import Testing
@testable import PuddleCore

@Suite struct SlicesTests {
    @Test func leavesOrdinaryPicturesWhole() {
        // A laptop, a phone, a wide strip, and nothing at all.
        for (width, height) in [(2880, 1800), (1170, 2532), (1000, 2400), (3000, 40), (0, 100), (100, 0)] {
            #expect(Slices(width: width, height: height, room: 499) == nil, "\(width) x \(height)")
        }
    }

    @Test(arguments: [(1000, 2401), (1440, 3600), (1000, 6000), (1440, 20_000), (300, 3000), (100, 90_000), (1, 5000)]) func showsAllOfATallPicture(_ width: Int, _ height: Int) throws {
        for room in [499.0, 516] {
            let slices = try #require(Slices(width: width, height: height, room: room))
            #expect(slices.parts.first?.lowerBound == 0 && slices.parts.last?.upperBound == height)
            #expect(slices.parts.count <= Slices.most && slices.width <= room && slices.width <= Double(width))
            let scale = Double(width) / slices.width
            for (part, next) in zip(slices.parts, slices.parts.dropFirst()) { #expect(abs(Double(part.upperBound - next.lowerBound) - Slices.overlap * scale) <= 1.01) }
            for part in slices.parts { #expect(!part.isEmpty && Double(part.count) / scale <= Slices.tallest + 1.01 / scale) }
        }
    }

    @Test func usesTheWholeWidth() throws {
        let page = try #require(Slices(width: 1000, height: 6000, room: 499))
        #expect(page.width == 499 && page.parts.count == 11)
        // It was 70 points wide in one piece.
        #expect(try #require(Slices(width: 1000, height: 200_000, room: 499)).width < 499, "Too tall for that many pages")
    }

    @Test func keepsATallPictureSharp() {
        #expect(Slices.side(width: 2880, height: 1800) == 1800)
        #expect(Slices.side(width: 1000, height: 6000) == 6000)
        #expect(Slices.side(width: 2800, height: 28_000) == 14_000)
        #expect(Slices.side(width: 100, height: 300) == 1800)
    }
}
