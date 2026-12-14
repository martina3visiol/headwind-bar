import AppKit

enum HeadwindIcon {
    static let blue = NSColor(srgbRed: 0, green: 111.0 / 255, blue: 169.0 / 255, alpha: 1)

    static func profile(in rect: NSRect, color: NSColor, compact: Bool) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }

        let transform = NSAffineTransform()
        transform.translateX(by: rect.minX, yBy: rect.minY)
        transform.scaleX(by: rect.width / 100, yBy: rect.height / 100)
        transform.concat()

        let silhouette = NSBezierPath()
        silhouette.move(to: NSPoint(x: 12, y: 12))
        silhouette.line(to: NSPoint(x: 21, y: 58))
        silhouette.line(to: NSPoint(x: 29, y: 64))
        silhouette.line(to: NSPoint(x: 34, y: 81))
        silhouette.curve(to: NSPoint(x: 66, y: 81),
                         controlPoint1: NSPoint(x: 36, y: 94),
                         controlPoint2: NSPoint(x: 64, y: 94))
        for point in [(71, 64), (79, 58), (88, 12), (74, 12), (68, 36), (32, 36), (26, 12)] {
            silhouette.line(to: NSPoint(x: point.0, y: point.1))
        }
        silhouette.close()

        let slotHeight: CGFloat = compact ? 6 : 4
        silhouette.appendRoundedRect(NSRect(x: 40, y: 70, width: 20, height: slotHeight),
                                     xRadius: 2, yRadius: 2)
        silhouette.appendRoundedRect(NSRect(x: 36, y: 56, width: 28, height: slotHeight),
                                     xRadius: 2, yRadius: 2)
        if !compact {
            silhouette.appendRoundedRect(NSRect(x: 46, y: 45, width: 8, height: 5),
                                         xRadius: 2.5, yRadius: 2.5)
        }

        // Cut out the grille and LED so the background shows through.
        silhouette.windingRule = .evenOdd
        color.setFill()
        silhouette.fill()
    }

    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            profile(in: rect, color: .black, compact: true)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Headwind Bar"
        return image
    }

    static func panelImage() -> NSImage {
        NSImage(size: NSSize(width: 32, height: 32), flipped: false) { rect in
            profile(in: rect, color: .white, compact: false)
            return true
        }
    }
}
