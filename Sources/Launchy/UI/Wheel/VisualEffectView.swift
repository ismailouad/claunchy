import SwiftUI
import AppKit

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var appearance: NSAppearance? = nil

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.appearance = appearance
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.appearance = appearance
    }
}

struct GlassBackdropView: NSViewRepresentable {
    var cornerRadius: CGFloat
    var theme: WheelTheme
    var clearStyle: Bool = true
    var interactive: Bool = false

    func makeNSView(context: Context) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = clearStyle ? .clear : .regular
            glass.cornerRadius = cornerRadius
            glass.tintColor = resolvedTintColor
            if #available(macOS 27.0, *) {
                glass.effectIsInteractive = interactive
            }
            return glass
        } else {
            let vfx = NSVisualEffectView()
            vfx.material = .underWindowBackground
            vfx.blendingMode = .behindWindow
            vfx.state = .active
            vfx.appearance = resolvedAppearance
            vfx.wantsLayer = true
            vfx.layer?.cornerRadius = cornerRadius
            vfx.layer?.masksToBounds = true
            return vfx
        }
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if #available(macOS 26.0, *), let glass = nsView as? NSGlassEffectView {
            glass.style = clearStyle ? .clear : .regular
            glass.cornerRadius = cornerRadius
            glass.tintColor = resolvedTintColor
            if #available(macOS 27.0, *) {
                glass.effectIsInteractive = interactive
            }
        } else if let vfx = nsView as? NSVisualEffectView {
            vfx.appearance = resolvedAppearance
            vfx.layer?.cornerRadius = cornerRadius
        }
    }

    private var resolvedTintColor: NSColor? {
        switch theme {
        case .system:
            return nil
        case .dark:
            return NSColor.black.withAlphaComponent(0.24)
        case .light:
            return NSColor.white.withAlphaComponent(0.22)
        }
    }

    private var resolvedAppearance: NSAppearance? {
        switch theme {
        case .system: return nil
        case .dark: return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        }
    }
}
