// Mola uygulama ikonunu çizer ve AppIcon.appiconset içine bütün boyutlarıyla yazar.
// Kullanım: swift Scripts/make_icon.swift
import AppKit
import SwiftUI

let canvas: CGFloat = 1024
let scriptURL = URL(fileURLWithPath: CommandLine.arguments[0])
let root = scriptURL.deletingLastPathComponent().deletingLastPathComponent()
let iconset = root.appendingPathComponent("Mola/Resources/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!

func gradient(_ colors: [CGColor], _ locations: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: space, colors: colors as CFArray, locations: locations)!
}

func radialGlow(_ ctx: CGContext, at center: CGPoint, radius: CGFloat, color hex: UInt32, alpha: CGFloat) {
    ctx.drawRadialGradient(
        gradient([color(hex, alpha), color(hex, 0)]),
        startCenter: center, startRadius: 0,
        endCenter: center, endRadius: radius,
        options: []
    )
}

func drawIcon() -> CGImage {
    let ctx = CGContext(
        data: nil, width: Int(canvas), height: Int(canvas),
        bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!

    // macOS ikon ızgarası: 1024'lük tuvalde 824'lük yuvarlak kare
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let squircle = RoundedRectangle(cornerRadius: 186, style: .continuous).path(in: body).cgPath

    // Gölge
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: color(0x1A0B4A, 0.45))
    ctx.addPath(squircle)
    ctx.setFillColor(color(0x3D5BFF))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    // Ana gradyan: mor → mavi → pembe
    ctx.drawLinearGradient(
        gradient([color(0x5A22E0), color(0x3D5BFF), color(0xC04BFF), color(0xFF4FA8)], [0, 0.42, 0.74, 1]),
        start: CGPoint(x: body.minX, y: body.maxY),
        end: CGPoint(x: body.maxX, y: body.minY),
        options: []
    )
    // Derinlik için renk bulutları
    radialGlow(ctx, at: CGPoint(x: 300, y: 820), radius: 520, color: 0x7FD4FF, alpha: 0.55)
    radialGlow(ctx, at: CGPoint(x: 860, y: 220), radius: 460, color: 0xFF7AC8, alpha: 0.55)
    radialGlow(ctx, at: CGPoint(x: 180, y: 180), radius: 420, color: 0x2A0E8F, alpha: 0.55)

    // Üstten vuran ışık
    ctx.drawLinearGradient(
        gradient([color(0xFFFFFF, 0.30), color(0xFFFFFF, 0)]),
        start: CGPoint(x: 512, y: body.maxY),
        end: CGPoint(x: 512, y: 560),
        options: []
    )

    let center = CGPoint(x: 512, y: 512)
    let radius: CGFloat = 238
    let width: CGFloat = 66

    // Halkanın izi
    ctx.setLineWidth(width)
    ctx.setStrokeColor(color(0xFFFFFF, 0.2))
    ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
    ctx.strokePath()

    // Geri sayım yayı: tepeden saat yönünde %72
    let start = CGFloat.pi / 2
    let end = start - 2 * .pi * 0.72
    let arc = CGMutablePath()
    arc.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: true)
    let stroked = arc.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 10)

    // Parlama
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 46, color: color(0xBFF3FF, 0.85))
    ctx.addPath(stroked)
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillPath()
    ctx.restoreGState()

    // Yayın kendi gradyanı (beyaz → buz mavisi → açık pembe)
    ctx.saveGState()
    ctx.addPath(stroked)
    ctx.clip()
    ctx.drawLinearGradient(
        gradient([color(0xFFFFFF), color(0xD8F4FF), color(0xFFD9F0)]),
        start: CGPoint(x: 260, y: 780),
        end: CGPoint(x: 780, y: 240),
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
    // Yayın üst kenarında ince ışık
    ctx.drawLinearGradient(
        gradient([color(0xFFFFFF, 0.9), color(0xFFFFFF, 0)]),
        start: CGPoint(x: 512, y: 790),
        end: CGPoint(x: 512, y: 640),
        options: []
    )
    ctx.restoreGState()

    // Ortada duraklat işareti: iki yuvarlak çubuk
    let barWidth: CGFloat = 62, barHeight: CGFloat = 190, gap: CGFloat = 50
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x2A0E8F, 0.45))
    for x in [center.x - gap / 2 - barWidth, center.x + gap / 2] {
        let bar = CGRect(x: x, y: center.y - barHeight / 2, width: barWidth, height: barHeight)
        ctx.addPath(CGPath(roundedRect: bar, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2, transform: nil))
    }
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.restoreGState()

    // İnce cam kenar
    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()
    ctx.addPath(squircle)
    ctx.setLineWidth(8)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    ctx.drawLinearGradient(
        gradient([color(0xFFFFFF, 0.65), color(0xFFFFFF, 0.05)]),
        start: CGPoint(x: 512, y: body.maxY),
        end: CGPoint(x: 512, y: body.minY),
        options: []
    )
    ctx.restoreGState()

    return ctx.makeImage()!
}

func write(_ image: CGImage, pixels: Int, to url: URL) {
    let ctx = CGContext(
        data: nil, width: pixels, height: pixels,
        bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

try! FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
let master = drawIcon()

var images: [[String: String]] = []
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        write(master, pixels: points * scale, to: iconset.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}

let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try! JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: iconset.appendingPathComponent("Contents.json"))
let catalog = iconset.deletingLastPathComponent().appendingPathComponent("Contents.json")
try! JSONSerialization.data(withJSONObject: ["info": ["author": "xcode", "version": 1]], options: [.prettyPrinted, .sortedKeys])
    .write(to: catalog)
print("İkon yazıldı: \(iconset.path)")
