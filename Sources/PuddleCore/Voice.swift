/// What the frog says. Short, calm and a little dry. Buttons, settings and errors use plain words instead.
public enum Voice {
    public static let name = "Puddle"

    public static let hello = "Hello. I'm Puddle."

    static func count(_ number: Int) -> String {
        let words = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"]
        return words.indices.contains(number) ? words[number] : String(number)
    }

    public static func nearlyDry(_ number: Int) -> String {
        number == 1 ? "One is nearly dry. Keep it?" : "\(count(number)) are nearly dry. Keep any?"
    }

    /// What will happen to which ones, in plain words, for below what the frog says.
    public static func goes(_ captures: [Capture]) -> String {
        let named = captures.prefix(captures.count == 3 ? 3 : 2).map(\.inWords), more = captures.count - named.count
        let parts = named + (more > 0 ? ["\(more) others"] : [])
        let all = parts.count < 2 ? parts.joined() : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
        return all.prefix(1).uppercased() + all.dropFirst() + (captures.count == 1 ? " goes" : " go") + " to the Trash tomorrow."
    }

    public static func dried(_ number: Int) -> String {
        number == 1 ? "One dried up. It's in the Trash." : "\(count(number)) dried up. They're in the Trash."
    }

    /// The line at the top of the list.
    public static func greeting(drying: Int, nearlyDry number: Int, kept: Int) -> String {
        if number > 0 { return nearlyDry(number) }
        if drying == 0 { return kept == 0 ? "All dry here. Take a screenshot." : "Nothing in the puddle. The kept ones are safe." }
        return drying == 1 ? "One in the puddle." : "\(count(drying)) in the puddle."
    }

    public static func daysLeft(_ days: Int) -> String { days == 1 ? "1 day left" : "\(days) days left" }

    public static func tidy(_ number: Int, folder: String) -> String {
        number == 1 ? "1 older capture is still in \(folder)." : "\(number) older captures are still in \(folder)."
    }
}
