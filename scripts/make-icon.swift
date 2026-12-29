// Renders Dropshift's app icon and writes Resources/AppIcon.icns.
// Usage: swift scripts/make-icon.swift [preview.png]
import AppKit
import CoreGraphics

let canvas: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func linearGradient(_ ctx: CGContext, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

/// A card centered at `center`, rotated by `degrees`, drawn by `body` in card-local coordinates.
func card(_ ctx: CGContext, center: CGPoint, size: CGSize, degrees: CGFloat, body: (CGRect) -> Void) {
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y)
    ctx.rotate(by: degrees * .pi / 180)
    body(CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
    ctx.restoreGState()
}

func drawIcon(_ ctx: CGContext) {
    // Background squircle on Apple's macOS grid: 824pt body inside the 1024 canvas.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, 0.35))
    ctx.addPath(squircle); ctx.setFillColor(color(0x4B5BEF)); ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle); ctx.clip()
    linearGradient(ctx, [color(0x5B8CFF), color(0x6A4CF0), color(0x8A3FD8)],
                   from: CGPoint(x: 160, y: 924), to: CGPoint(x: 864, y: 100))
    // Soft top highlight.
    linearGradient(ctx, [color(0xFFFFFF, 0.18), color(0xFFFFFF, 0)],
                   from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 560))
    ctx.restoreGState()

    let cardSize = CGSize(width: 330, height: 400)

    // Back card: the "before" file, translucent.
    card(ctx, center: CGPoint(x: 400, y: 545), size: cardSize, degrees: 9) { r in
        let path = CGPath(roundedRect: r, cornerWidth: 44, cornerHeight: 44, transform: nil)
        ctx.addPath(path); ctx.setFillColor(color(0xFFFFFF, 0.28)); ctx.fillPath()
        ctx.addPath(path); ctx.setStrokeColor(color(0xFFFFFF, 0.55)); ctx.setLineWidth(8); ctx.strokePath()
    }

    // Front card: the "after" file, a photo.
    card(ctx, center: CGPoint(x: 610, y: 450), size: cardSize, degrees: -7) { r in
        let path = CGPath(roundedRect: r, cornerWidth: 44, cornerHeight: 44, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: color(0x1A0B5C, 0.45))
        ctx.addPath(path); ctx.setFillColor(color(0xFFFFFF)); ctx.fillPath()
        ctx.restoreGState()

        let photo = r.insetBy(dx: 30, dy: 30)
        ctx.saveGState()
        ctx.addPath(CGPath(roundedRect: photo, cornerWidth: 22, cornerHeight: 22, transform: nil)); ctx.clip()
        linearGradient(ctx, [color(0xBFE3FF), color(0xFFE3C7)],
                       from: CGPoint(x: 0, y: photo.maxY), to: CGPoint(x: 0, y: photo.minY))
        // Sun.
        ctx.setFillColor(color(0xFFB938))
        ctx.fillEllipse(in: CGRect(x: photo.maxX - 120, y: photo.maxY - 125, width: 72, height: 72))
        // Mountains.
        func mountain(_ pts: [CGPoint], _ c: CGColor) {
            ctx.move(to: pts[0]); pts.dropFirst().forEach { ctx.addLine(to: $0) }
            ctx.closePath(); ctx.setFillColor(c); ctx.fillPath()
        }
        mountain([CGPoint(x: photo.minX - 20, y: photo.minY), CGPoint(x: photo.minX + 95, y: photo.minY + 175),
                  CGPoint(x: photo.minX + 230, y: photo.minY)], color(0x7C8CF8))
        mountain([CGPoint(x: photo.minX + 70, y: photo.minY), CGPoint(x: photo.minX + 205, y: photo.minY + 225),
                  CGPoint(x: photo.maxX + 30, y: photo.minY)], color(0x5A3FD6))
        ctx.restoreGState()
    }

    // Arrow arcing from the back card over and down onto the front card.
    let start = CGPoint(x: 315, y: 790), control = CGPoint(x: 650, y: 935), tip = CGPoint(x: 800, y: 690)
    let dx = tip.x - control.x, dy = tip.y - control.y, len = (dx * dx + dy * dy).squareRoot()
    let dir = CGPoint(x: dx / len, y: dy / len)          // direction at the tip
    let normal = CGPoint(x: -dir.y, y: dir.x)
    let headLength: CGFloat = 105, headHalfWidth: CGFloat = 70
    let base = CGPoint(x: tip.x - dir.x * headLength, y: tip.y - dir.y * headLength)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 18, color: color(0x1A0B5C, 0.35))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)        // one shadow for shaft + head
    ctx.setStrokeColor(color(0xFFFFFF)); ctx.setFillColor(color(0xFFFFFF))
    ctx.setLineWidth(44); ctx.setLineCap(.round)
    let shaftEnd = CGPoint(x: base.x + dir.x * 20, y: base.y + dir.y * 20)
    ctx.move(to: start); ctx.addQuadCurve(to: shaftEnd, control: control); ctx.strokePath()
    ctx.setLineWidth(18); ctx.setLineJoin(.round)
    ctx.move(to: tip)
    ctx.addLine(to: CGPoint(x: base.x + normal.x * headHalfWidth, y: base.y + normal.y * headHalfWidth))
    ctx.addLine(to: CGPoint(x: base.x - normal.x * headHalfWidth, y: base.y - normal.y * headHalfWidth))
    ctx.closePath(); ctx.drawPath(using: .fillStroke)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}

func render(_ pixels: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.scaleBy(x: CGFloat(pixels) / canvas, y: CGFloat(pixels) / canvas)
    drawIcon(ctx)
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    precondition(CGImageDestinationFinalize(dest))
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appending(path: "AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    writePNG(render(size), to: iconset.appending(path: "icon_\(size)x\(size).png"))
    writePNG(render(size * 2), to: iconset.appending(path: "icon_\(size)x\(size)@2x.png"))
}
let icns = root.appending(path: "Resources/AppIcon.icns")
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", icns.path]
try task.run(); task.waitUntilExit()
precondition(task.terminationStatus == 0, "iconutil failed")
try? FileManager.default.removeItem(at: iconset)
print("Wrote \(icns.path)")

if CommandLine.arguments.count > 1 {
    writePNG(render(1024), to: URL(fileURLWithPath: CommandLine.arguments[1]))
}
