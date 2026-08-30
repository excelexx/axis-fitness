import AppKit
import CoreGraphics
import Foundation

// Renders the Axis app icon at 1024x1024.
//
// The mark is two capture marks and the axis between them: an earlier
// reference and a later check-in, with the line that relates them. That is
// literally what the app does, and it reads at 40pt as a single glyph rather
// than as detail that disappears.
let size = 1024.0
let scale = size / 1024.0

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: Int(size), height: Int(size),
    bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

func rgb(_ hex: UInt32) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: 1
    )
}

// Tokens.ink from Theme.swift. A dark ground rather than the orange: the
// accent is the subject, and a full-bleed accent leaves nothing for it to be
// an accent against.
ctx.setFillColor(rgb(0x1C1C1E))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

let cx = size / 2
// The axis: a single stroke from lower-left to upper-right, the direction the
// whole product is about.
ctx.setLineCap(.round)
ctx.setLineWidth(58 * scale)
ctx.setStrokeColor(rgb(0x3A3A3E))
// Starts at the reference ring's edge, not its centre, so the stroke does not
// cut through the hollow.
let edge = 104.0 * cos(.pi / 4)
ctx.move(to: CGPoint(x: (300 + edge) * scale, y: (300 + edge) * scale))
ctx.addLine(to: CGPoint(x: 724 * scale, y: 724 * scale))
ctx.strokePath()

// The earlier reference: hollow, because a baseline is a position, not a
// result.
ctx.setLineWidth(56 * scale)
ctx.setStrokeColor(rgb(0x75757D))
ctx.strokeEllipse(in: CGRect(
    x: 300 * scale - 104 * scale, y: 300 * scale - 104 * scale,
    width: 208 * scale, height: 208 * scale
))

// The later check-in: filled, in Body orange (Module.body accent).
ctx.setFillColor(rgb(0xFF5A3D))
ctx.fillEllipse(in: CGRect(
    x: 724 * scale - 128 * scale, y: 724 * scale - 128 * scale,
    width: 256 * scale, height: 256 * scale
))

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(CommandLine.arguments[1])")
_ = cx
