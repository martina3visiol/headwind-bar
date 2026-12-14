import Foundation

enum WindowLayout {
    static func controlsSize(visibleSize: NSSize) -> NSSize {
        NSSize(width: min(340, max(1, visibleSize.width - 16)),
               height: min(520, max(1, visibleSize.height - 24)))
    }
    static func toastFrame(visibleFrame: NSRect) -> NSRect {
        let width = min(220, max(1, visibleFrame.width - 16))
        let height = min(140, max(1, visibleFrame.height - 16))
        return NSRect(x: visibleFrame.midX - width / 2,
                      y: visibleFrame.minY + min(72, max(8, visibleFrame.height - height - 8)),
                      width: width, height: height)
    }
}

enum SpeedAdjustment {
    static func next(current: Int, direction: Int) -> Int {
        let base = max(0, min(100, current))
        return max(0, min(100, base + (direction > 0 ? 10 : direction < 0 ? -10 : 0)))
    }
}
