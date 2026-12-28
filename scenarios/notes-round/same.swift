// Whether two pictures look the same: swift same.swift one.png other.png
import AppKit

func pixels(_ path: String) -> (width: Int, height: Int, bytes: [UInt8])? {
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    guard let context = CGContext(
        data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return nil }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return (image.width, image.height, bytes)
}

guard CommandLine.arguments.count == 3, let one = pixels(CommandLine.arguments[1]), let other = pixels(CommandLine.arguments[2]) else { print("can't read both pictures"); exit(2) }
guard one.width == other.width, one.height == other.height else { print("\(one.width) x \(one.height) against \(other.width) x \(other.height)"); exit(1) }
let different = stride(from: 0, to: one.bytes.count, by: 4).count { start in (0..<4).contains { abs(Int(one.bytes[start + $0]) - Int(other.bytes[start + $0])) > 16 } }
print("\(different) of \(one.width * one.height) pixels differ")
// A wrong digit in the price changes hundreds.
exit(different <= 20 ? 0 : 1)
