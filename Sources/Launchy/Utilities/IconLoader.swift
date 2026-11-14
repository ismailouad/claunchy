import AppKit

final class IconLoader {
    static let shared = IconLoader()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 256
    }

    func icon(for path: String, size: CGFloat = 64) -> NSImage {
        let key = "\(path)#\(Int(size))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let image: NSImage
        if FileManager.default.fileExists(atPath: path) {
            image = NSWorkspace.shared.icon(forFile: path)
        } else {
            image = NSImage(systemSymbolName: "questionmark.app.dashed", accessibilityDescription: nil)
                ?? NSImage()
        }

        let copy = (image.copy() as? NSImage) ?? image
        copy.size = NSSize(width: size, height: size)
        cache.setObject(copy, forKey: key)
        return copy
    }

    func invalidate(path: String) {
        // NSCache doesn't support prefix eviction directly; clearing is cheap for small icon sets.
        cache.removeAllObjects()
    }
}
