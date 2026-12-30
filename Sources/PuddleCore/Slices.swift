/// A very tall picture, such as a whole web page, cut into parts for a report. On one page it would be shrunk until nobody can read it.
public struct Slices: Equatable, Sendable {
    /// How wide each part is shown, in points.
    public let width: Double
    /// The rows of the picture in each part, in pixels from the top. Each begins a little before the last one ends, so that a line of text is whole in one of them.
    public let parts: [Range<Int>]

    /// Taller than a phone's screenshot, which can still be read in one piece.
    static let tall = 2.4
    /// In points. Two parts fit below each other on a page.
    public static let tallest = 320.0
    static let overlap = 24.0
    /// 12 pages. An even taller picture is shown narrower.
    static let most = 24

    /// Nothing for a picture that fits as it is.
    /// - Parameter width: the size of the picture, in pixels.
    /// - Parameter room: how wide the page is, in points.
    public init?(width: Int, height: Int, room: Double) {
        guard Self.isTall(width: width, height: height), room > 0 else { return nil }
        let step = Self.tallest - Self.overlap, ratio = Double(height) / Double(width)
        // Never larger than one point for a pixel.
        let shown = min(room, Double(width), (Double(Self.most) * step + Self.overlap) / ratio)
        // As many as needed, all of one height.
        let all = shown * ratio, count = min(Self.most, max(1, Int(((all - Self.overlap) / step).rounded(.up))))
        let tall = (all + Double(count - 1) * Self.overlap) / Double(count), scale = Double(width) / shown
        self.width = shown
        parts = (0..<count).map { number in
            let top = Double(number) * (tall - Self.overlap)
            return Int((top * scale).rounded())..<(number == count - 1 ? height : min(height, Int(((top + tall) * scale).rounded())))
        }
    }

    public static func isTall(width: Int, height: Int) -> Bool { width > 0 && height > 0 && Double(height) / Double(width) > tall }

    /// The longest side that a picture needs in a report, in pixels: sharp enough to read when it is printed or zoomed in.
    public static func side(width: Int, height: Int) -> Int {
        let usual = 1800
        return isTall(width: width, height: height) ? max(usual, Int(Double(min(width, 1400)) * Double(height) / Double(width))) : usual
    }
}
