import Foundation
import CoreGraphics

struct WheelGeometry {
    static func itemPosition(
        index: Int,
        count: Int,
        radius: CGFloat,
        center: CGPoint
    ) -> CGPoint {
        guard count > 0 else { return center }
        let angle = clockAngle(forIndex: index, count: count)
        return CGPoint(
            x: center.x + radius * CGFloat(sin(angle)),
            y: center.y - radius * CGFloat(cos(angle))
        )
    }

    /// Angle in radians measured clockwise from 12 o'clock (0 ..< 2π)
    static func clockAngle(forIndex index: Int, count: Int) -> Double {
        guard count > 0 else { return 0 }
        let sector = (2.0 * Double.pi) / Double(count)
        return sector * Double(index)
    }

    static func sectorSpan(count: Int) -> Double {
        guard count > 0 else { return 2.0 * Double.pi }
        return (2.0 * Double.pi) / Double(count)
    }

    static func index(
        at point: CGPoint,
        center: CGPoint,
        count: Int,
        deadzoneRadius: CGFloat,
        maxRadius: CGFloat? = nil
    ) -> Int? {
        guard count > 0 else { return nil }
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = hypot(dx, dy)
        if distance < deadzoneRadius {
            return nil
        }
        if let maxRadius, distance > maxRadius {
            return nil
        }
        if count == 1 {
            return 0
        }

        var angle = atan2(Double(dx), Double(-dy))
        if angle < 0 {
            angle += 2.0 * Double.pi
        }

        let sector = (2.0 * Double.pi) / Double(count)
        let shifted = (angle + sector / 2.0).truncatingRemainder(dividingBy: 2.0 * Double.pi)
        return Int(shifted / sector) % count
    }

    /// Returns the next matching index for a typed character (cycling forward from currentIndex)
    static func nextMatchingIndex(
        for character: Character,
        in items: [LaunchItem],
        currentIndex: Int?
    ) -> (index: Int, matchCount: Int)? {
        let lower = Character(character.lowercased())
        let matchingIndices = items.indices.filter { items[$0].triggerCharacter == lower }
        guard !matchingIndices.isEmpty else { return nil }

        if let currentIndex,
           let pos = matchingIndices.firstIndex(of: currentIndex) {
            let nextPos = (pos + 1) % matchingIndices.count
            return (matchingIndices[nextPos], matchingIndices.count)
        }
        return (matchingIndices[0], matchingIndices.count)
    }

    /// Selects the item closest to a cardinal direction (up/down/left/right)
    static func indexInDirection(
        dx: CGFloat,
        dy: CGFloat,
        count: Int,
        currentIndex: Int?
    ) -> Int? {
        guard count > 0 else { return nil }
        if count == 1 { return 0 }
        // If nothing selected, pick the item closest to the arrow direction
        if currentIndex == nil {
            let targetPoint = CGPoint(x: dx * 100, y: dy * 100)
            return index(at: targetPoint, center: .zero, count: count, deadzoneRadius: 0)
        }
        // Step clockwise for Right/Down, counter-clockwise for Left/Up
        let step = (dx > 0 || dy > 0) ? 1 : -1
        return ((currentIndex ?? 0) + step + count) % count
    }
}
