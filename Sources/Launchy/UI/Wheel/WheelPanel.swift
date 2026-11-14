import AppKit
import Carbon.HIToolbox

final class WheelPanel: NSPanel {
    var onKeyAction: ((NSEvent) -> Bool)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        acceptsMouseMovedEvents = true
    }

    override func keyDown(with event: NSEvent) {
        if let onKeyAction, onKeyAction(event) {
            return
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        // Handle Esc natively as fallback
        NotificationCenter.default.post(name: .launchyDismissRequested, object: nil)
    }
}

extension Notification.Name {
    static let launchyDismissRequested = Notification.Name("LaunchyDismissRequested")
}
