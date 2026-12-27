import CoreText
import Foundation
import ImageIO
import PuddleCore

/// Draws the numbers of pins into a picture, for agents and reports, which can't point with a mouse.
nonisolated enum Marks {
    /// Large enough to read in a picture of this size.
    static func radius(width: Int, height: Int) -> CGFloat { min(44, max(11, CGFloat(max(width, height)) / 60)) }

    static func draw(_ pins: [Pin], on image: CGImage) -> CGImage? {
        let width = image.width, height = image.height
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let all = CGRect(x: 0, y: 0, width: width, height: height), white = CGColor(red: 1, green: 1, blue: 1, alpha: 1)
        // A window's screenshot has clear corners, which a JPEG would turn black.
        context.setFillColor(white)
        context.fill(all)
        context.draw(image, in: all)
        let radius = radius(width: width, height: height)
        let font = CTFontCreateUIFontForLanguage(.emphasizedSystem, radius * 1.15, nil) ?? CTFontCreateWithName("Helvetica-Bold" as CFString, radius * 1.15, nil)
        for (pin, number) in zip(pins, 1...) {
            // Counted from the bottom here.
            let place = CGPoint(x: pin.x * Double(width), y: (1 - pin.y) * Double(height))
            let circle = CGRect(x: place.x - radius, y: place.y - radius, width: 2 * radius, height: 2 * radius)
            context.setFillColor(white)
            context.fillEllipse(in: circle.insetBy(dx: -radius * 0.18, dy: -radius * 0.18))
            context.setFillColor(CGColor(red: 0.71, green: 0.31, blue: 0.16, alpha: 1))
            context.fillEllipse(in: circle)
            let text = CFAttributedStringCreate(nil, String(number) as CFString, [kCTFontAttributeName: font, kCTForegroundColorAttributeName: white] as CFDictionary)
            let line = CTLineCreateWithAttributedString(text!)
            let size = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            context.textPosition = CGPoint(x: place.x - size.midX, y: place.y - size.midY)
            CTLineDraw(line, context)
        }
        return context.makeImage()
    }

    /// The size of a picture as somebody sees it, so with its turning done.
    static func size(of picture: URL) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil), let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = about[kCGImagePropertyPixelWidth] as? Int, let height = about[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0
        else { return nil }
        let isOnItsSide = (about[kCGImagePropertyOrientation] as? Int).map { $0 >= 5 } ?? false
        return isOnItsSide ? (height, width) : (width, height)
    }

    /// Turned the right way, and no larger than `side`.
    static func small(_ picture: URL, side: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side,
        ] as CFDictionary)
    }
}
