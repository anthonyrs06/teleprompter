import AppKit
import Observation
import QuartzCore
import SwiftUI
import TelepromptCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let state = PrompterStateMachine()
    private var editorWindow: NSWindow?
    private var hudPanel: FloatingPrompterPanel?
    private var menuBarController: MenuBarController?
    private var hotkeyManager: GlobalHotkeyManager?

    private var frameTimer: Timer?
    private var lastFrameTimestamp: CFTimeInterval = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()
        setupWindows()
        setupMenuBar()
        setupHotkeys()
        observeStateChanges()

        // Start with HUD ready under the webcam and the editor open so the user can paste immediately.
        state.showHUD()
        hudPanel?.applyState()
        openEditorWindow()
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopScrollTimer()
        hotkeyManager?.unregister()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openEditorWindow()
        return true
    }

    private func setupWindows() {
        let hudView = PrompterHUDView(
            state: state,
            onSnapToCamera: { [weak self] in
                self?.hudPanel?.snapToCameraCenter()
            },
            onOpenEditor: { [weak self] in
                self?.openEditorWindow()
            },
            onHideHUD: { [weak self] in
                self?.state.hideHUD()
            }
        )
        hudPanel = FloatingPrompterPanel(state: state, contentView: AnyView(hudView))

        let editorView = ScriptEditorView(
            state: state,
            onLaunchPrompter: { [weak self] startPlaying in
                guard let self else { return }
                self.state.showHUD()
                self.hudPanel?.applyState()
                if self.state.settings.hudFrame == nil {
                    self.hudPanel?.snapToCameraCenter()
                }
                if startPlaying {
                    self.state.togglePlayback()
                }
            },
            onSnapToCamera: { [weak self] in
                guard let self else { return }
                self.state.showHUD()
                self.hudPanel?.applyState()
                self.hudPanel?.snapToCameraCenter()
            }
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 880, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Teleprompt — Script Studio"
        window.titlebarAppearsTransparent = false
        window.isReleasedWhenClosed = false
        window.center()
        window.contentView = NSHostingView(rootView: editorView)
        editorWindow = window
    }

    private func setupMenuBar() {
        menuBarController = MenuBarController(
            state: state,
            onOpenEditor: { [weak self] in
                self?.openEditorWindow()
            },
            onSnapToCamera: { [weak self] in
                self?.hudPanel?.snapToCameraCenter()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
    }

    private func setupHotkeys() {
        let manager = GlobalHotkeyManager { [weak self] action in
            guard let self else { return }
            self.handleHotkey(action)
        }
        manager.register()
        hotkeyManager = manager
    }

    private func handleHotkey(_ action: GlobalHotkeyAction) {
        switch action {
        case .togglePlayPause:
            if !state.isHUDVisible {
                state.showHUD()
            }
            state.togglePlayback()
        case .speedUp:
            state.adjustSpeed(by: 15)
        case .speedDown:
            state.adjustSpeed(by: -15)
        case .nudgeBackLine:
            state.nudgeLines(-1)
        case .nudgeForwardLine:
            state.nudgeLines(1)
        case .nudgeBackPage:
            state.nudgePage(-1)
        case .nudgeForwardPage:
            state.nudgePage(1)
        case .resetToTop:
            state.resetScroll()
        case .toggleGhostMode:
            if !state.isHUDVisible {
                state.showHUD()
            }
            state.toggleClickThrough()
        case .toggleHUD:
            state.toggleHUDVisibility()
        }
    }

    private func openEditorWindow() {
        NSApp.activate(ignoringOtherApps: true)
        editorWindow?.makeKeyAndOrderFront(nil)
    }

    private func observeStateChanges() {
        withObservationTracking {
            _ = state.isHUDVisible
            _ = state.isClickThrough
            _ = state.isPlaying
            _ = state.settings.hideFromScreenShare
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.syncPanelAndTimer()
                self.observeStateChanges()
            }
        }
        syncPanelAndTimer()
    }

    private func syncPanelAndTimer() {
        hudPanel?.applyState()
        menuBarController?.updateIcon()
        if state.isPlaying {
            startScrollTimerIfNeeded()
        } else {
            stopScrollTimer()
        }
    }

    private func startScrollTimerIfNeeded() {
        guard frameTimer == nil else { return }
        lastFrameTimestamp = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = CACurrentMediaTime()
                let delta = now - self.lastFrameTimestamp
                self.lastFrameTimestamp = now
                self.state.tick(deltaTime: delta)
                if !self.state.isPlaying {
                    self.stopScrollTimer()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        frameTimer = timer
    }

    private func stopScrollTimer() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Teleprompt")
        appMenu.addItem(withTitle: "About Teleprompt", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Teleprompt", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Teleprompt", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // File menu
        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: "File")
        let newScriptItem = NSMenuItem(title: "New Script", action: #selector(createNewScriptFromMenu), keyEquivalent: "n")
        newScriptItem.target = self
        fileMenu.addItem(newScriptItem)
        let closeItem = NSMenuItem(title: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileMenu.addItem(closeItem)
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        // Edit menu (essential for Cmd+C / Cmd+V / Cmd+A / Cmd+Z in Script Editor)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        let editorItem = NSMenuItem(title: "Script Studio", action: #selector(openEditorFromMenu), keyEquivalent: "e")
        editorItem.target = self
        windowMenu.addItem(editorItem)
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func createNewScriptFromMenu() {
        openEditorWindow()
        state.createScript(title: "Untitled Script", body: "")
    }

    @objc private func openEditorFromMenu() {
        openEditorWindow()
    }
}
