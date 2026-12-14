import AppKit
import Foundation

@main
struct RenderIcon {
    static func main() throws {
        let size = NSSize(width: 1024, height: 1024)
        // Produce a 1024-pixel source even on Retina displays.
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        let background = NSRect(origin: .zero, size: size).insetBy(dx: 60, dy: 60)
        HeadwindIcon.blue.setFill()
        NSBezierPath(roundedRect: background, xRadius: 205, yRadius: 205).fill()
        HeadwindIcon.profile(in: background.insetBy(dx: 114, dy: 114), color: .white, compact: false)
        NSGraphicsContext.restoreGraphicsState()
        try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
