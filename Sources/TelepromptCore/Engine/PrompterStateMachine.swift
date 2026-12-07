import Foundation
import Observation

@MainActor
@Observable
public final class PrompterStateMachine {
    public private(set) var scripts: [ScriptDocument]
    public var selectedScriptID: UUID?
    public var settings: PrompterSettings {
        didSet {
            let clamped = settings.clamped()
            if clamped != settings {
                settings = clamped
                return
            }
            persistSettings()
        }
    }

    public private(set) var scrollEngine: ScrollEngine
    public var isHUDVisible: Bool = false
    public var isClickThrough: Bool = false
    public private(set) var viewportWidth: Double = 680
    public private(set) var viewportHeight: Double = 200

    private let repository: ScriptRepository
    private let settingsStore: SettingsStore

    public init(
        repository: ScriptRepository = ScriptRepository(),
        settingsStore: SettingsStore = SettingsStore()
    ) {
        self.repository = repository
        self.settingsStore = settingsStore
        let loadedScripts = (try? repository.loadScripts()) ?? [ScriptDocument.welcomeScript()]
        self.scripts = loadedScripts
        self.selectedScriptID = loadedScripts.first?.id
        self.settings = settingsStore.load()
        self.scrollEngine = ScrollEngine()
    }

    public var selectedScript: ScriptDocument? {
        guard let id = selectedScriptID else { return scripts.first }
        return scripts.first(where: { $0.id == id }) ?? scripts.first
    }

    public var isPlaying: Bool {
        scrollEngine.isPlaying
    }

    public var scrollOffset: Double {
        scrollEngine.offset
    }

    public var maxScrollOffset: Double {
        scrollEngine.maxOffset
    }

    public var progress: Double {
        scrollEngine.progress
    }

    public var currentPointsPerSecond: Double {
        ScrollEngine.pointsPerSecond(
            wordsPerMinute: settings.wordsPerMinute,
            fontSize: settings.fontSize,
            lineSpacing: settings.lineSpacing,
            viewportWidth: viewportWidth,
            horizontalPadding: settings.horizontalPadding
        )
    }

    // MARK: - Playback & Scrolling

    public func play() {
        scrollEngine.play()
    }

    public func pause() {
        scrollEngine.pause()
    }

    public func togglePlayback() {
        scrollEngine.togglePlayback()
    }

    public func resetScroll() {
        scrollEngine.reset()
    }

    public func adjustSpeed(by deltaWPM: Double) {
        var updated = settings
        updated.wordsPerMinute += deltaWPM
        settings = updated.clamped()
    }

    public func nudge(by deltaPoints: Double) {
        scrollEngine.nudge(by: deltaPoints)
    }

    /// Height of one rendered line of script text, used for fine-grained remote nudges.
    public var lineHeight: Double {
        settings.fontSize * 1.32 + max(0, settings.lineSpacing)
    }

    /// Moves the script by whole lines. Positive moves forward (text up), negative moves back.
    public func nudgeLines(_ count: Int) {
        scrollEngine.nudge(by: Double(count) * lineHeight)
    }

    /// Moves the script by most of a screen. Positive moves forward, negative moves back.
    public func nudgePage(_ direction: Int) {
        let pageHeight = max(lineHeight, viewportHeight * 0.8)
        scrollEngine.nudge(by: Double(direction) * pageHeight)
    }

    public func seek(to offset: Double) {
        scrollEngine.seek(to: offset)
    }

    public func tick(deltaTime: Double) {
        scrollEngine.step(deltaTime: deltaTime, pointsPerSecond: currentPointsPerSecond)
    }

    public func updateScrollMetrics(contentHeight: Double, viewportHeight: Double, viewportWidth: Double) {
        self.viewportWidth = max(240, viewportWidth)
        self.viewportHeight = max(40, viewportHeight)
        let maxOffset = max(0, contentHeight - viewportHeight)
        scrollEngine.setMaxOffset(maxOffset)
    }

    // MARK: - HUD & Privacy Controls

    public func toggleClickThrough() {
        isClickThrough.toggle()
    }

    public func setClickThrough(_ enabled: Bool) {
        isClickThrough = enabled
    }

    public func toggleHUDVisibility() {
        isHUDVisible.toggle()
        if !isHUDVisible {
            pause()
        }
    }

    public func showHUD() {
        isHUDVisible = true
    }

    public func hideHUD() {
        isHUDVisible = false
        pause()
    }

    public func toggleScreenShareProtection() {
        settings.hideFromScreenShare.toggle()
    }

    // MARK: - Script Management

    public func selectScript(id: UUID) {
        guard scripts.contains(where: { $0.id == id }) else { return }
        selectedScriptID = id
        scrollEngine.reset()
    }

    @discardableResult
    public func createScript(title: String = "Untitled Script", body: String = "") -> ScriptDocument {
        let doc = ScriptDocument(title: title, body: body, updatedAt: Date())
        scripts.insert(doc, at: 0)
        selectedScriptID = doc.id
        scrollEngine.reset()
        persistScripts()
        return doc
    }

    public func updateSelectedScript(title: String? = nil, body: String? = nil) {
        guard let targetID = selectedScript?.id,
              let index = scripts.firstIndex(where: { $0.id == targetID }) else {
            return
        }
        var updated = scripts[index]
        if let title { updated.title = title }
        if let body { updated.body = body }
        updated.updatedAt = Date()
        scripts[index] = updated
        persistScripts()
    }

    public func deleteScript(id: UUID) {
        scripts.removeAll { $0.id == id }
        if scripts.isEmpty {
            let fresh = ScriptDocument(title: "New Script", body: "")
            scripts = [fresh]
        }
        if selectedScriptID == id || !scripts.contains(where: { $0.id == selectedScriptID }) {
            selectedScriptID = scripts.first?.id
            scrollEngine.reset()
        }
        persistScripts()
    }

    private func persistScripts() {
        try? repository.saveScripts(scripts)
    }

    private func persistSettings() {
        try? settingsStore.save(settings)
    }
}
