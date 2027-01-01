/// The room below the tabs, in points. It is the same for all three, because macOS redraws the menu bar's window in several steps when its size changes, and that blinks.
/// So it goes by everything there is, not by the open tab or by what a search finds.
public enum ListRoom {
    public static let row = 58.0, title = 24.0, search = 32.0
    /// Enough for a few words where a list is empty.
    static let least = 120.0, most = 420.0

    /// - Parameters:
    ///   - puddle: how many captures have days left, and how many of those are on their last day.
    ///   - hasPacks: an open pack has fields and buttons below its list, so it wants all the room.
    public static func height(puddle: Int, lastDay: Int, kept: Int, hasPacks: Bool) -> Double {
        if hasPacks { return search + most }
        let titles = lastDay == 0 ? 0 : lastDay == puddle ? 1 : 2
        let needed = max(Double(puddle) * row + Double(titles) * title, Double(kept) * row) + 6
        return search + min(max(needed, least), most)
    }
}
