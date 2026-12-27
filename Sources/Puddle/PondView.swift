import PuddleCore
import SwiftUI

/// The frog in its pond, at the top of the window. Drawn once for each state: nothing in it moves.
struct PondView: View {
    let scenery: Scenery
    @Environment(\.colorScheme) private var scheme

    static let size = CGSize(width: 112, height: 76)

    var body: some View {
        let ink = Ink(isDark: scheme == .dark)
        Canvas { context, _ in
            let ground = CGRect(origin: .zero, size: Self.size)
            context.fill(Path(ground), with: .linearGradient(Gradient(colors: [ink.sky, ink.ground]), startPoint: .zero, endPoint: CGPoint(x: 0, y: ground.maxY)))
            reed(in: context, foot: CGPoint(x: 13, y: 58), height: 30, lean: -2)
            reed(in: context, foot: CGPoint(x: 20, y: 60), height: 20, lean: 3)
            pond(in: context, ink)
            var frog = context
            frog.translateBy(x: 27, y: 8)
            frog.scaleBy(x: 0.31, y: 0.31)
            self.frog(in: frog)
            if scenery.water > 0.3 {
                context.stroke(drawing("M42 62 Q58 68 74 62"), with: .color(ink.shine.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipShape(.rect(cornerRadius: 10))
        .accessibilityHidden(true)
    }

    // MARK: Parts

    private func reed(in context: GraphicsContext, foot: CGPoint, height: CGFloat, lean: CGFloat) {
        let tip = CGPoint(x: foot.x + lean * 1.6, y: foot.y - height)
        var stalk = Path()
        stalk.move(to: foot)
        stalk.addQuadCurve(to: tip, control: CGPoint(x: foot.x + lean, y: foot.y - height / 2))
        context.stroke(stalk, with: .color(Ink.leaf), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        var head = Path()
        head.move(to: CGPoint(x: tip.x, y: tip.y - 8))
        head.addLine(to: CGPoint(x: tip.x, y: tip.y + 2))
        context.stroke(head, with: .color(Ink.reed), style: StrokeStyle(lineWidth: 4, lineCap: .round))
    }

    private func pond(in context: GraphicsContext, _ ink: Ink) {
        let middle = CGPoint(x: 58, y: 61), wide = 46.0, high = 10.0, share = scenery.water
        func ellipse(_ x: Double, _ y: Double, dx: Double = 0, dy: Double = 0) -> Path {
            Path(ellipseIn: CGRect(x: middle.x + dx - x, y: middle.y + dy - y, width: 2 * x, height: 2 * y))
        }
        context.stroke(ellipse(wide, high), with: .color(ink.rim), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
        context.fill(ellipse(wide * share, high * share), with: .color(ink.deep))
        context.fill(ellipse(wide * share * 0.88, high * share * 0.8, dy: -1.5), with: .color(ink.water))
        context.fill(ellipse(wide * share * 0.34, high * share * 0.16, dx: -wide * share * 0.25, dy: -high * share * 0.3), with: .color(ink.shine.opacity(0.8)))
    }

    /// In the 200 by 200 box of the app's icon, `assets/Puddle.svg`.
    private func frog(in context: GraphicsContext) {
        let line = StrokeStyle(lineWidth: 4.5, lineCap: .round)
        func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
            context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)), with: .color(color))
        }
        context.fill(drawing("M100 58 Q162 58 164 116 Q166 180 100 180 Q34 180 36 116 Q38 58 100 58 Z"), with: .color(Ink.skin))
        context.fill(drawing("M164 116 Q166 180 100 180 Q70 180 54 168 Q150 170 146 78 Q162 92 164 116 Z"), with: .color(Ink.shade))
        for x: CGFloat in [64, 136] {
            circle(x, 58, 23, Ink.skin)
            if scenery.mood == .asleep {
                context.stroke(drawing("M\(x - 10) 58 Q\(x) 67 \(x + 10) 58"), with: .color(Ink.line), style: line)
            } else {
                circle(x, 57, 15, .white)
                circle(x, scenery.mood == .alert ? 56 : 58, scenery.mood == .alert ? 6.5 : 8.5, Ink.eye)
                circle(x + 3, 54, 2.6, .white)
            }
        }
        context.fill(drawing("M100 112 Q140 112 140 144 Q138 178 100 178 Q62 178 60 144 Q60 112 100 112 Z"), with: .color(Ink.belly))
        context.stroke(drawing(scenery.mood == .alert ? "M80 97 Q100 101 120 97" : "M66 90 Q100 110 134 90"), with: .color(Ink.line), style: line)
        for x: CGFloat in [50, 150] { context.fill(Path(ellipseIn: CGRect(x: x - 8, y: 86, width: 16, height: 10)), with: .color(Ink.cheek.opacity(0.75))) }
    }

    private struct Ink {
        static let skin = Color(hex: 0x669C85), shade = Color(hex: 0x558973), belly = Color(hex: 0xF6EEDC), line = Color(hex: 0x2C4A3F)
        static let eye = Color(hex: 0x12161B), cheek = Color(hex: 0xE9967A), leaf = Color(hex: 0x4C7F6C), reed = Color(hex: 0x8A5A3A)
        let sky, ground, rim, water, deep, shine: Color

        init(isDark: Bool) {
            sky = Color(hex: isDark ? 0x33463F : 0xFCE9D2)
            ground = Color(hex: isDark ? 0x4A3F37 : 0xF2C7A8)
            rim = Color(hex: isDark ? 0xC9A58A : 0xA86F4C)
            water = Color(hex: isDark ? 0x3F7F9D : 0x4A90B0)
            deep = Color(hex: isDark ? 0x28566D : 0x39718F)
            shine = Color(hex: isDark ? 0x6FA9C0 : 0x8FC2D6)
        }
    }
}

/// Takes the few path commands of an SVG that the frog needs: M, L, Q and Z, with spaces between.
private func drawing(_ text: String) -> Path {
    var path = Path(), numbers: [CGFloat] = [], command: Character = "M"
    func finish() {
        switch (command, numbers.count) {
        case ("M", 2): path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
        case ("L", 2): path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
        case ("Q", 4): path.addQuadCurve(to: CGPoint(x: numbers[2], y: numbers[3]), control: CGPoint(x: numbers[0], y: numbers[1]))
        default: break
        }
        numbers = []
    }
    for word in text.split(separator: " ") {
        var rest = word
        if let first = word.first, first.isLetter {
            finish()
            command = first
            rest = word.dropFirst()
            if first == "Z" { path.closeSubpath() }
        }
        if let number = Double(rest) { numbers.append(number) }
    }
    finish()
    return path
}

extension Color {
    fileprivate init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
