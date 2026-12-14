import AppKit
import Foundation

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)
image.lockFocus()
let rect = NSRect(origin: .zero, size: size).insetBy(dx: 60, dy: 60)
NSColor(calibratedRed: 0.06, green: 0.25, blue: 0.35, alpha: 1).setFill()
NSBezierPath(roundedRect: rect, xRadius: 205, yRadius: 205).fill()
if let symbol = NSImage(systemSymbolName: "fanblades.fill", accessibilityDescription: nil) {
    let tinted = symbol.withSymbolConfiguration(.init(paletteColors: [.white])) ?? symbol
    tinted.draw(in: NSRect(x: 242, y: 242, width: 540, height: 540))
}
image.unlockFocus()
let representation = NSBitmapImageRep(data: image.tiffRepresentation!)!
try representation.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
