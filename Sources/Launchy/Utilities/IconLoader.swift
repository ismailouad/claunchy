import AppKit

final class IconLoader {
    static let shared = IconLoader()

    private let cache = NSCache<NSString, NSImage>()
    private var memoryPressureSource: DispatchSourceMemoryPressure?

    private init() {
        cache.countLimit = 48
        cache.totalCostLimit = 4 * 1024 * 1024 // 4 MB max decoded icon cache

        let source = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        source.setEventHandler { [weak self] in
            self?.cache.removeAllObjects()
        }
        source.resume()
        self.memoryPressureSource = source
    }

    func icon(for path: String, size: CGFloat = 64) -> NSImage {
        let clampedPointSize = min(max(size, 24), 72)
        let key = "\(path)#\(Int(clampedPointSize))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let sourceImage: NSImage
        if FileManager.default.fileExists(atPath: path) {
            sourceImage = NSWorkspace.shared.icon(forFile: path)
        } else {
            sourceImage = NSImage(systemSymbolName: "questionmark.app.dashed", accessibilityDescription: nil)
                ?? NSImage()
        }

        let rendered = Self.downsample(sourceImage, pointSize: clampedPointSize)
        let pixelDim = Int(clampedPointSize * 2)
        let estimatedCost = pixelDim * pixelDim * 4
        cache.setObject(rendered, forKey: key, cost: estimatedCost)
        return rendered
    }

    func clearCache() {
        cache.removeAllObjects()
    }

    /// Renders multi-resolution .icns NSImage into a single compact @2x bitmap representation
    /// so we don't retain 512px/1024px bitmaps in RAM.
    private static func downsample(_ image: NSImage, pointSize: CGFloat) -> NSImage {
        let scale: CGFloat = 2.0
        let pixelSide = Int(pointSize * scale)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelSide,
            pixelsHigh: pixelSide,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return image
        }
        rep.size = NSSize(width: pointSize, height: pointSize)

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            ctx.imageInterpolation = .high
            image.draw(
                in: NSRect(x: 0, y: 0, width: pointSize, height: pointSize),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
        }
        NSGraphicsContext.restoreGraphicsState()

        let result = NSImage(size: NSSize(width: pointSize, height: pointSize))
        result.addRepresentation(rep)
        return result
    }
}
