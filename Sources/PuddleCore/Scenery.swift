/// What the little pond at the top of the window shows. The words beside it always say the same.
public struct Scenery: Equatable, Sendable {
    public enum Mood: Equatable, Sendable { case calm, alert, asleep }

    public let mood: Mood
    /// How much of the pond has water, from 0 to 1.
    public let water: Double

    /// More captures, more water. Six fill it, so that it still changes in an ordinary week.
    public init(drying: Int, nearlyDry: Int) {
        mood = drying <= 0 ? .asleep : nearlyDry > 0 ? .alert : .calm
        water = [0.2, 0.4, 0.55, 0.7, 0.8, 0.9, 1][min(max(drying, 0), 6)]
    }

    private init(mood: Mood, water: Double) { (self.mood, self.water) = (mood, water) }

    /// For somebody who hasn't started yet: awake, and waiting for the first one.
    public static let hello = Scenery(mood: .calm, water: 0.55)
}
