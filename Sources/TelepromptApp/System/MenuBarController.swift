import AppKit
import TelepromptCore

@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let state: PrompterStateMachine

    private let onOpenEditor: () -> Void
    private let onSnapToCamera: () -> Void
    private let onQuit: () -> Void

    init(
        state: PrompterStateMachine,
        onOpenEditor: @escaping () -> Void,
        onSnapToCamera: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.state = state
        self.onOpenEditor = onOpenEditor
        self.onSnapToCamera = onSnapToCamera
        self.onQuit = onQuit
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        menu.delegate = self
        statusItem.menu = menu
        updateIcon()
    }

    func updateIcon() {
        guard let button = statusItem.button else { return }
        let symbolName: String
        if state.isClickThrough {
            symbolName = "hand.raised.slash.fill"
        } else if state.isPlaying {
            symbolName = "play.rectangle.fill"
        } else {
            symbolName = "text.viewfinder"
        }
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Teleprompt")
        image?.isTemplate = true
        button.image = image
        button.toolTip = state.isClickThrough
            ? "Teleprompt (Ghost Mode Active — click menu or press ⌥G to restore controls)"
            : "Teleprompt"
    }

    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()

        let hudTitle = state.isHUDVisible ? "Hide Teleprompter  (⌥H)" : "Show Teleprompter  (⌥H)"
        menu.addItem(makeItem(title: hudTitle, action: #selector(toggleHUD)))

        let playTitle = state.isPlaying ? "Pause Scrolling  (⌥Space)" : "Start Scrolling  (⌥Space)"
        menu.addItem(makeItem(title: playTitle, action: #selector(togglePlayback)))

        menu.addItem(makeItem(title: "Reset Script to Top  (⌥R)", action: #selector(resetScroll)))
        menu.addItem(.separator())

        let ghostItem = makeItem(title: "Ghost Mode — Click-Through  (⌥G)", action: #selector(toggleGhost))
        ghostItem.state = state.isClickThrough ? .on : .off
        menu.addItem(ghostItem)

        let shieldItem = makeItem(title: "Hide from Zoom Screen Share", action: #selector(toggleShield))
        shieldItem.state = state.settings.hideFromScreenShare ? .on : .off
        menu.addItem(shieldItem)

        menu.addItem(makeItem(title: "Snap Under Laptop Camera", action: #selector(snapCamera)))
        menu.addItem(.separator())

        menu.addItem(makeItem(title: "Open Script Editor", action: #selector(openEditor)))
        menu.addItem(.separator())
        menu.addItem(makeItem(title: "Quit Teleprompt", action: #selector(quitApp)))
    }

    private func makeItem(title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func toggleHUD() {
        state.toggleHUDVisibility()
    }

    @objc private func togglePlayback() {
        if !state.isHUDVisible {
            state.showHUD()
        }
        state.togglePlayback()
    }

    @objc private func resetScroll() {
        state.resetScroll()
    }

    @objc private func toggleGhost() {
        state.toggleClickThrough()
    }

    @objc private func toggleShield() {
        state.toggleScreenShareProtection()
    }

    @objc private func snapCamera() {
        if !state.isHUDVisible {
            state.showHUD()
        }
        onSnapToCamera()
    }

    @objc private func openEditor() {
        onOpenEditor()
    }

    @objc private func quitApp() {
        onQuit()
    }
}
