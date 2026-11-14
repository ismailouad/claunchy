import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output_iconset_dir>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    // 1. Background Squircle
    let inset = size * 0.08
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.50, green: 0.72, blue: 0.96, alpha: 1.0),
        CGColor(red: 0.28, green: 0.56, blue: 0.89, alpha: 1.0)
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: size * 0.5, y: rect.maxY),
            end: CGPoint(x: size * 0.5, y: rect.minY),
            options: []
        )
    }

    // Subtle inner highlight border
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.35))
    ctx.setLineWidth(max(1.0, size * 0.012))
    ctx.strokePath()
    ctx.restoreGState()

    // 2. Frosted Radial Donut Ring
    let center = CGPoint(x: size * 0.5, y: size * 0.5)
    let outerR = size * 0.325
    let innerR = size * 0.135

    let donutPath = CGMutablePath()
    donutPath.addArc(center: center, radius: outerR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    donutPath.addArc(center: center, radius: innerR, startAngle: 0, endAngle: .pi * 2, clockwise: true)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.018), blur: size * 0.04, color: CGColor(red: 0.04, green: 0.14, blue: 0.32, alpha: 0.32))
    ctx.addPath(donutPath)
    ctx.setFillColor(CGColor(red: 0.88, green: 0.93, blue: 0.99, alpha: 0.88))
    ctx.fillPath(using: .evenOdd)
    ctx.restoreGState()

    // 3. Highlighted Upper-Right Wedge (between 0° and 48° in CG coordinates -> upper right!)
    let startRad: CGFloat = 0.02
    let endRad: CGFloat = .pi * 0.27
    let wedgePath = CGMutablePath()
    wedgePath.addArc(center: center, radius: outerR, startAngle: startRad, endAngle: endRad, clockwise: false)
    wedgePath.addArc(center: center, radius: innerR, startAngle: endRad, endAngle: startRad, clockwise: true)
    wedgePath.closeSubpath()

    ctx.saveGState()
    ctx.addPath(wedgePath)
    ctx.clip()
    let wedgeColors = [
        CGColor(red: 0.16, green: 0.55, blue: 0.98, alpha: 0.95),
        CGColor(red: 0.08, green: 0.42, blue: 0.88, alpha: 0.95)
    ] as CFArray
    if let wedgeGrad = CGGradient(colorsSpace: colorSpace, colors: wedgeColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            wedgeGrad,
            start: CGPoint(x: center.x, y: center.y + outerR),
            end: CGPoint(x: center.x + outerR, y: center.y),
            options: []
        )
    }
    ctx.restoreGState()

    // 4. Yellow App Square Badge inside highlighted wedge
    let midAngle = (startRad + endRad) * 0.5
    let midR = (innerR + outerR) * 0.51
    let badgeSize = size * 0.092
    let bx = center.x + midR * cos(midAngle) - badgeSize * 0.5
    let by = center.y + midR * sin(midAngle) - badgeSize * 0.5
    let badgeRect = CGRect(x: bx, y: by, width: badgeSize, height: badgeSize)
    let badgePath = CGPath(roundedRect: badgeRect, cornerWidth: badgeSize * 0.22, cornerHeight: badgeSize * 0.22, transform: nil)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.006), blur: size * 0.015, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.25))
    ctx.addPath(badgePath)
    ctx.setFillColor(CGColor(red: 1.0, green: 0.84, blue: 0.04, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Ring outline polish
    ctx.addArc(center: center, radius: outerR, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.45))
    ctx.setLineWidth(max(1.0, size * 0.008))
    ctx.strokePath()

    guard let cgImage = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    if let data = renderIcon(pixelSize: px) {
        try data.write(to: outputDir.appendingPathComponent(filename))
    }
}
print("Generated iconset at \(outputDir.path)")
