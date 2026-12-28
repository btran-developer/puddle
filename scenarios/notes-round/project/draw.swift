// Draws the card: swift draw.swift card.png
import AppKit

struct Card: Decodable { let title, text, price, button, titleColor, buttonColor: String }

func color(_ hex: String) -> NSColor {
    let number = Int(hex.dropFirst(), radix: 16) ?? 0
    return NSColor(srgbRed: CGFloat(number >> 16 & 255) / 255, green: CGFloat(number >> 8 & 255) / 255, blue: CGFloat(number & 255) / 255, alpha: 1)
}

guard CommandLine.arguments.count == 2 else { print("usage: swift draw.swift <picture.png>"); exit(2) }
let card = try JSONDecoder().decode(Card.self, from: Data(contentsOf: URL(fileURLWithPath: "card.json")))
let picture = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: 800, pixelsHigh: 480, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)

func write(_ text: String, x: CGFloat, y: CGFloat, size: CGFloat, color: NSColor, weight: NSFont.Weight = .regular) {
    (text as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
}

NSColor.white.setFill()
NSRect(x: 0, y: 0, width: 800, height: 480).fill()
color(card.titleColor).setFill()
NSRect(x: 0, y: 460, width: 800, height: 20).fill()
write(card.title, x: 48, y: 350, size: 52, color: color(card.titleColor), weight: .bold)
write(card.text, x: 48, y: 290, size: 26, color: .darkGray)
write(card.price, x: 48, y: 84, size: 64, color: .black, weight: .semibold)
color(card.buttonColor).setFill()
NSBezierPath(roundedRect: NSRect(x: 480, y: 76, width: 272, height: 88), xRadius: 20, yRadius: 20).fill()
write(card.button, x: 526, y: 100, size: 32, color: .white, weight: .semibold)

try picture.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
