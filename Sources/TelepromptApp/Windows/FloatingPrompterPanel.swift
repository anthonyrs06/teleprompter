import AppKit
import SwiftUI
import TelepromptCore

@MainActor
final class FloatingPrompterPanel: NSPanel, NSWindowDelegate {
    private let state: PrompterStateMachine
    private var isProgrammaticFrameChange = false

    static let defaultSize = NSSize(width: 700, height: 230)
    static let minimumSize = NSSize(width: 380, height: 150)

    init(state: PrompterStateMachine, contentView: AnyView) {
        self.state = state

        let initialRect: NSRect
        if let saved = state.settings.hudFrame {
            initialRect = NSRect(x: saved.x, y: saved.y, width: saved.width, height: saved.height)
        } else {
            initialRect = Self.cameraCenteredRect(size: Self.defaultSize, on: NSScreen.main)
        }

        super.init(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )

        delegate = self
        title = "Teleprompt Overlay"
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        minSize = Self.minimumSize
        isReleasedWhenClosed = false

        let hosting = NSHostingView(rootView: contentView)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        self.contentView = hosting

        applyState()
    }

    /// Never take keyboard focus. Clicking the overlay must not pull arrow keys away from
    /// Google Slides (or any presentation app); teleprompter control uses global hotkeys instead.
    override var canBecomeKey: Bool {
        false
    }

    override var canBecomeMain: Bool {
        false
    }

    func applyState() {
        sharingType = state.settings.hideFromScreenShare ? .none : .readOnly
        ignoresMouseEvents = state.isClickThrough
        isMovableByWindowBackground = !state.isClickThrough

        if state.isHUDVisible {
            if !isVisible {
                orderFrontRegardless()
            }
        } else {
            if isVisible {
                orderOut(nil)
            }
        }
    }

    func snapToCameraCenter() {
        let targetScreen = screen ?? NSScreen.main ?? NSScreen.screens.first
        let currentSize = NSSize(
            width: max(Self.minimumSize.width, min(frame.width, (targetScreen?.visibleFrame.width ?? 1200) - 40)),
            height: max(Self.minimumSize.height, min(frame.height, (targetScreen?.visibleFrame.height ?? 800) * 0.5))
        )
        let targetRect = Self.cameraCenteredRect(size: currentSize, on: targetScreen)
        isProgrammaticFrameChange = true
        setFrame(targetRect, display: true, animate: true)
        isProgrammaticFrameChange = false
        persistCurrentFrame()
    }

    static func cameraCenteredRect(size: NSSize, on screen: NSScreen?) -> NSRect {
        guard let visible = (screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else {
            return NSRect(x: 300, y: 600, width: size.width, height: size.height)
        }
        let width = min(size.width, visible.width - 32)
        let height = min(size.height, visible.height - 32)
        let x = visible.midX - (width / 2.0)
        let y = visible.maxY - height - 8.0
        return NSRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: height.rounded())
    }

    func windowDidMove(_ notification: Notification) {
        guard !isProgrammaticFrameChange else { return }
        persistCurrentFrame()
    }

    func windowDidResize(_ notification: Notification) {
        guard !isProgrammaticFrameChange else { return }
        persistCurrentFrame()
    }

    private func persistCurrentFrame() {
        let rect = WindowRect(
            x: Double(frame.origin.x),
            y: Double(frame.origin.y),
            width: Double(frame.size.width),
            height: Double(frame.size.height)
        )
        if state.settings.hudFrame != rect {
            state.settings.hudFrame = rect
        }
    }
}
