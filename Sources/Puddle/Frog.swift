import AppKit
import PuddleCore
import SwiftUI

enum Look {
    static let frog = Color(red: 0.40, green: 0.61, blue: 0.52)
    static let water = Color(red: 0.25, green: 0.55, blue: 0.70)
    static let warm = Color(red: 0.80, green: 0.42, blue: 0.24)
}

/// The timer: a puddle that gets smaller. The days are always written beside it.
struct PuddleMark: View {
    let daysLeft: Int

    var body: some View {
        let share = 0.3 + 0.7 * Double(min(daysLeft, Drying.days)) / Double(Drying.days)
        ZStack {
            Ellipse().strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            Ellipse().fill(Drying.stage(daysLeft: daysLeft) == .nearlyDry ? Look.warm : Look.water)
                .frame(width: 20 * share, height: 9 * share)
        }
        .frame(width: 20, height: 9)
        .accessibilityHidden(true)
    }
}

/// The frog looking out of its puddle, in one color, so that macOS can tint it for the menu bar.
enum MenuBarFrog {
    /// One for each water level, because the menu bar asks again after every look.
    private static var made: [Double: NSImage] = [:]

    /// - Parameter water: how much of the pond is full, from 0 to 1.
    static func image(water: Double) -> NSImage {
        if let image = made[water] { return image }
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for x in [3.0, 11.0] { NSBezierPath(ovalIn: NSRect(x: x, y: 9.5, width: 6, height: 6)).fill() }
            NSBezierPath(roundedRect: NSRect(x: 2, y: 4.5, width: 16, height: 9), xRadius: 5, yRadius: 4.5).fill()
            NSBezierPath(ovalIn: NSRect(x: 10 - 10 * water, y: 1, width: 20 * water, height: 2)).fill()
            // Eyes and mouth are holes.
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            for x in [4.7, 12.7] { NSBezierPath(ovalIn: NSRect(x: x, y: 11.2, width: 2.6, height: 2.6)).fill() }
            let mouth = NSBezierPath()
            mouth.move(to: NSPoint(x: 6, y: 9))
            mouth.curve(to: NSPoint(x: 14, y: 9), controlPoint1: NSPoint(x: 8, y: 7), controlPoint2: NSPoint(x: 12, y: 7))
            mouth.lineWidth = 1.2
            mouth.lineCapStyle = .round
            NSColor.black.setStroke()
            mouth.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = Voice.name
        made[water] = image
        return image
    }
}
