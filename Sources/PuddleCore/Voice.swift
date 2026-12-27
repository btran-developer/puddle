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
