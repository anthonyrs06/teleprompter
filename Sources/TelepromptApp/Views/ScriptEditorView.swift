import SwiftUI
import TelepromptCore

struct ScriptEditorView: View {
    @Bindable var state: PrompterStateMachine
    let onLaunchPrompter: (Bool) -> Void
    let onSnapToCamera: () -> Void

    @State private var searchText = ""
    @State private var showShortcuts = false

    private var filteredScripts: [ScriptDocument] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return state.scripts }
        return state.scripts.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.body.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 300)
        } detail: {
            editorDetail
        }
        .frame(minWidth: 740, minHeight: 500)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button {
                    state.createScript(title: "Untitled Script", body: "")
                } label: {
                    Label("New Script", systemImage: "plus")
                }
                .help("Create a new script (⌘N)")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showShortcuts.toggle()
                } label: {
                    Label("Shortcuts", systemImage: "keyboard")
                }
                .popover(isPresented: $showShortcuts, arrowEdge: .bottom) {
                    shortcutsSheet
                }

                Button {
                    onSnapToCamera()
                } label: {
                    Label("Snap Under Camera", systemImage: "camera.metering.center.weighted")
                }
                .help("Position the floating teleprompter right beneath your webcam")

                Button {
                    onLaunchPrompter(false)
                } label: {
                    Label(state.isHUDVisible ? "Focus Prompter" : "Open Prompter", systemImage: "rectangle.inset.filled.on.rectangle")
                }
                .help("Open or bring the floating transparent overlay to the front")

                Button {
                    onLaunchPrompter(true)
                } label: {
                    Label(state.isPlaying ? "Pause" : "Present", systemImage: state.isPlaying ? "pause.fill" : "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: [.command])
                .help("Open teleprompter under camera and start scrolling (⌘↩)")
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 12))
                TextField("Filter scripts…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            .padding(10)

            List(selection: Binding(
                get: { state.selectedScript?.id },
                set: { newID in
                    if let newID {
                        state.selectScript(id: newID)
                    }
                }
            )) {
                ForEach(filteredScripts) { script in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(script.title.isEmpty ? "Untitled Script" : script.title)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                        HStack(spacing: 6) {
                            Text("\(script.wordCount) words")
                            Text("·")
                            Text(script.formattedDuration(wordsPerMinute: state.settings.wordsPerMinute))
                        }
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 3)
                    .tag(script.id)
                    .contextMenu {
                        Button("Duplicate") {
                            state.createScript(
                                title: "\(script.title) Copy",
                                body: script.body
                            )
                        }
                        Divider()
                        Button("Delete", role: .destructive) {
                            state.deleteScript(id: script.id)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
    }

    @ViewBuilder
    private var editorDetail: some View {
        if let script = state.selectedScript {
            VStack(spacing: 0) {
                // Title & quick cue strip
                VStack(alignment: .leading, spacing: 10) {
                    TextField(
                        "Script Title",
                        text: Binding(
                            get: { script.title },
                            set: { state.updateSelectedScript(title: $0) }
                        )
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .bold))

                    HStack(spacing: 8) {
                        Text("Insert cue:")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        cueChip("[PAUSE]") { appendToBody(" [PAUSE] ") }
                        cueChip("[SMILE]") { appendToBody(" [SMILE] ") }
                        cueChip("[BREATHE]") { appendToBody(" [BREATHE] ") }
                        cueChip("Divider ---") { appendToBody("\n\n---\n\n") }
                        cueChip("**Highlight**") { appendToBody(" **key point** ") }

                        Spacer()

                        HStack(spacing: 5) {
                            Image(systemName: state.settings.hideFromScreenShare ? "eye.slash.fill" : "eye.fill")
                                .font(.system(size: 11))
                            Text(state.settings.hideFromScreenShare ? "Hidden on Zoom share" : "Visible on share")
                                .font(.caption.weight(.medium))
                        }
                        .foregroundStyle(state.settings.hideFromScreenShare ? Color.green : Color.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (state.settings.hideFromScreenShare ? Color.green : Color.orange).opacity(0.14),
                            in: Capsule()
                        )
                        .onTapGesture {
                            state.toggleScreenShareProtection()
                        }
                        .help("Click to toggle Zoom screen-share invisibility")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 12)

                Divider()

                // Main Paste / Type Editor
                ZStack(alignment: .topLeading) {
                    TextEditor(
                        text: Binding(
                            get: { script.body },
                            set: { state.updateSelectedScript(body: $0) }
                        )
                    )
                    .font(.system(size: 15, weight: .regular))
                    .lineSpacing(6)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if script.body.isEmpty {
                        Text("Paste or start typing your presentation script here…\n\nTip: Wrap cues in [BRACKETS] (like [PAUSE] or [SLIDE 3]), use **bold** for emphasis, and --- for section breaks.")
                            .font(.system(size: 15))
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 21)
                            .padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }
                }

                Divider()

                // Bottom metrics & quick HUD tuning bar
                HStack(spacing: 14) {
                    Label("\(script.wordCount) words", systemImage: "text.word.spacing")
                    Text("·").foregroundStyle(.secondary)
                    Label(
                        "~\(script.formattedDuration(wordsPerMinute: state.settings.wordsPerMinute)) at \(Int(state.settings.wordsPerMinute)) WPM",
                        systemImage: "clock"
                    )

                    Spacer()

                    HStack(spacing: 6) {
                        Text("Speed")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { state.settings.wordsPerMinute },
                                set: { state.settings.wordsPerMinute = $0 }
                            ),
                            in: PrompterSettings.wpmRange,
                            step: 5
                        )
                        .frame(width: 90)
                        .controlSize(.small)
                    }

                    HStack(spacing: 6) {
                        Text("Opacity")
                            .foregroundStyle(.secondary)
                        Slider(
                            value: Binding(
                                get: { state.settings.backgroundOpacity },
                                set: { state.settings.backgroundOpacity = $0 }
                            ),
                            in: PrompterSettings.backgroundOpacityRange
                        )
                        .frame(width: 80)
                        .controlSize(.small)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.bar)
            }
        } else {
            ContentUnavailableView("No Script Selected", systemImage: "doc.text")
        }
    }

    private func cueChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .controlSize(.mini)
    }

    private func appendToBody(_ snippet: String) {
        guard let current = state.selectedScript?.body else { return }
        state.updateSelectedScript(body: current + snippet)
    }

    private var shortcutsSheet: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Global Hotkeys")
                .font(.headline)
            Text("These work system-wide even while Zoom, Keynote, or Chrome is active.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            shortcutRow("⌥ Space", "Play / Pause Auto-Scroll")
            shortcutRow("⌥ ↑ / ⌥ ↓", "Increase / Decrease Speed (±15 WPM)")
            shortcutRow("⌥ ← / ⌥ →", "Nudge One Line Backward / Forward")
            shortcutRow("⌥ ⇧ ← / →", "Jump One Page Backward / Forward")
            shortcutRow("⌥ R", "Reset Script to Top")
            shortcutRow("⌥ G", "Toggle Ghost Mode (Click-Through)")
            shortcutRow("⌥ H", "Show / Hide Teleprompter Overlay")
            shortcutRow("⌘ ↩", "Present from Editor")
        }
        .padding(16)
        .frame(width: 300)
    }

    private func shortcutRow(_ key: String, _ desc: String) -> some View {
        HStack {
            Text(key)
                .font(.caption.monospaced().weight(.semibold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
            Text(desc)
                .font(.caption)
            Spacer()
        }
    }
}
