import AppKit
import SwiftUI
import TelepromptCore

struct PrompterHUDView: View {
    @Bindable var state: PrompterStateMachine
    let onSnapToCamera: () -> Void
    let onOpenEditor: () -> Void
    let onHideHUD: () -> Void

    @State private var isHovering = false
    @State private var showAppearancePopover = false
    @State private var contentHeight: CGFloat = 0

    private var blocks: [ScriptBlock] {
        ScriptCueFormatter.parse(state.selectedScript?.body ?? "")
    }

    private var controlsVisible: Bool {
        if state.isClickThrough { return false }
        return !state.isPlaying || isHovering || showAppearancePopover
    }

    var body: some View {
        GeometryReader { outerGeo in
            let viewportSize = outerGeo.size

            ZStack {
                // Translucent dark glass backdrop
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black.opacity(state.settings.backgroundOpacity))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(
                                state.isClickThrough
                                    ? Color.cyan.opacity(0.28)
                                    : Color.white.opacity(isHovering ? 0.24 : 0.12),
                                lineWidth: 1
                            )
                    )

                // Scrolling script layer
                scrollingViewport(viewportSize: viewportSize)
                    .scaleEffect(x: state.settings.mirrorHorizontally ? -1 : 1, y: 1)

                // Subtle reading guide aligned near top-third (closest to MacBook camera)
                if state.settings.showReadingGuide {
                    readingGuideOverlay(height: viewportSize.height)
                        .allowsHitTesting(false)
                }

                // Trackpad / mouse wheel manual scrub layer
                if !state.isClickThrough {
                    ScrollWheelCaptureView { deltaY in
                        // Scrolling down moves text up (increases offset)
                        state.nudge(by: -Double(deltaY) * 1.4)
                    }
                    .allowsHitTesting(false)
                }

                // Top progress hairline (always softly visible)
                VStack {
                    GeometryReader { barGeo in
                        ZStack(alignment: .leading) {
                            Rectangle()
                                .fill(Color.white.opacity(0.08))
                            Rectangle()
                                .fill(state.isPlaying ? Color.cyan.opacity(0.85) : Color.white.opacity(0.45))
                                .frame(width: barGeo.size.width * CGFloat(state.progress))
                        }
                    }
                    .frame(height: 2.5)
                    .clipShape(Capsule())
                    .padding(.horizontal, 18)
                    .padding(.top, 5)
                    Spacer()
                }
                .allowsHitTesting(false)

                // Chrome controls (auto-hide while playing unless hovering)
                VStack(spacing: 0) {
                    if controlsVisible {
                        topControlBar
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    Spacer()
                    if controlsVisible {
                        bottomControlBar
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
                .animation(.easeInOut(duration: 0.18), value: controlsVisible)

                // Ghost Mode indicator badge
                if state.isClickThrough {
                    VStack {
                        HStack {
                            Spacer()
                            HStack(spacing: 5) {
                                Image(systemName: "hand.raised.slash.fill")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Ghost Mode · ⌥G")
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .foregroundStyle(Color.cyan.opacity(0.9))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55), in: Capsule())
                            .padding(.top, 10)
                            .padding(.trailing, 12)
                        }
                        Spacer()
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .onHover { hovering in
                isHovering = hovering
            }
            .onChange(of: viewportSize) { _, newSize in
                state.updateScrollMetrics(
                    contentHeight: Double(contentHeight),
                    viewportHeight: Double(newSize.height),
                    viewportWidth: Double(newSize.width)
                )
            }
            .onChange(of: contentHeight) { _, newHeight in
                state.updateScrollMetrics(
                    contentHeight: Double(newHeight),
                    viewportHeight: Double(viewportSize.height),
                    viewportWidth: Double(viewportSize.width)
                )
            }
            .onAppear {
                state.updateScrollMetrics(
                    contentHeight: Double(contentHeight),
                    viewportHeight: Double(viewportSize.height),
                    viewportWidth: Double(viewportSize.width)
                )
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func scrollingViewport(viewportSize: CGSize) -> some View {
        let topLeadIn = max(36, viewportSize.height * 0.28)
        let bottomLeadOut = max(80, viewportSize.height * 0.65)

        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: CGFloat(state.settings.lineSpacing)) {
                Color.clear.frame(height: topLeadIn)

                if blocks.isEmpty {
                    Text("Paste or type a script in the Editor to begin.")
                        .font(.system(size: CGFloat(state.settings.fontSize), weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                } else {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        renderBlock(block)
                    }
                }

                Color.clear.frame(height: bottomLeadOut)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CGFloat(state.settings.horizontalPadding))
            .background(
                GeometryReader { contentGeo in
                    Color.clear
                        .preference(key: ContentHeightPreferenceKey.self, value: contentGeo.size.height)
                }
            )
            .offset(y: -CGFloat(state.scrollOffset))
        }
        .frame(width: viewportSize.width, height: viewportSize.height, alignment: .topLeading)
        .clipped()
        .onPreferenceChange(ContentHeightPreferenceKey.self) { measured in
            if abs(measured - contentHeight) > 0.5 {
                contentHeight = measured
            }
        }
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: .black, location: 0.14),
                    .init(color: .black, location: 0.84),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    @ViewBuilder
    private func renderBlock(_ block: ScriptBlock) -> some View {
        switch block {
        case .spacer:
            Color.clear
                .frame(height: CGFloat(state.settings.fontSize * 0.45))

        case .divider:
            HStack(spacing: 8) {
                Rectangle()
                    .fill(Color.cyan.opacity(0.45))
                    .frame(height: 1.5)
                Image(systemName: "diamond.fill")
                    .font(.system(size: 7))
                    .foregroundStyle(Color.cyan.opacity(0.65))
                Rectangle()
                    .fill(Color.cyan.opacity(0.45))
                    .frame(height: 1.5)
            }
            .padding(.vertical, 6)

        case let .paragraph(segments):
            buildAttributedParagraph(segments)
                .lineSpacing(CGFloat(state.settings.lineSpacing * 0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func buildAttributedParagraph(_ segments: [InlineSegment]) -> Text {
        let baseSize = CGFloat(state.settings.fontSize)
        let textOpacity = state.settings.textOpacity

        return segments.reduce(Text("")) { partial, segment in
            switch segment {
            case let .text(value):
                return partial + Text(value)
                    .font(.system(size: baseSize, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(textOpacity))

            case let .emphasis(value):
                return partial + Text(value)
                    .font(.system(size: baseSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 1.0, green: 0.88, blue: 0.42).opacity(textOpacity))

            case let .cue(label):
                return partial + Text(" [\(label.uppercased())] ")
                    .font(.system(size: max(13, baseSize * 0.62), weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.cyan.opacity(min(1.0, textOpacity)))
            }
        }
    }

    private func readingGuideOverlay(height: CGFloat) -> some View {
        let guideY = max(36, height * 0.28)
        let bandHeight = CGFloat(state.settings.fontSize * 1.45)

        return VStack(spacing: 0) {
            Spacer().frame(height: guideY - 4)
            HStack(spacing: 0) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.cyan.opacity(0.75))
                    .padding(.leading, 8)

                Rectangle()
                    .fill(Color.white.opacity(0.055))
                    .frame(height: bandHeight)
                    .overlay(alignment: .top) {
                        Rectangle().fill(Color.cyan.opacity(0.18)).frame(height: 0.5)
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Color.cyan.opacity(0.18)).frame(height: 0.5)
                    }
                    .padding(.horizontal, 6)

                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.cyan.opacity(0.75))
                    .padding(.trailing, 8)
            }
            Spacer()
        }
    }

    private var topControlBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(state.selectedScript?.title ?? "Teleprompt")
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .foregroundStyle(Color.white.opacity(0.85))
            }

            Spacer()

            // Screen-Share Shield pill
            Button {
                state.toggleScreenShareProtection()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.settings.hideFromScreenShare ? "eye.slash.fill" : "eye.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text(state.settings.hideFromScreenShare ? "Hidden from Zoom" : "Visible on Share")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(state.settings.hideFromScreenShare ? Color.green : Color.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    (state.settings.hideFromScreenShare ? Color.green : Color.orange).opacity(0.16),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .help("Toggle macOS screen-capture protection (hides this overlay during Zoom screen sharing)")

            Button(action: onSnapToCamera) {
                Image(systemName: "camera.metering.center.weighted")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Snap directly under your laptop webcam")

            Button(action: onOpenEditor) {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Open Script Editor")

            Button(action: onHideHUD) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Hide Overlay (⌥H)")
        }
        .padding(.horizontal, 12)
        .padding(.top, 11)
        .padding(.bottom, 6)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.75), Color.black.opacity(0.0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var bottomControlBar: some View {
        HStack(spacing: 10) {
            // Play / Pause
            Button {
                state.togglePlayback()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text(state.isPlaying ? "Pause" : "Play")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(state.isPlaying ? Color.orange : Color.cyan, in: Capsule())
            }
            .buttonStyle(.plain)
            .help("Play / Pause (⌥Space)")

            // Rewind & Reset
            Button {
                state.nudge(by: -120)
            } label: {
                Image(systemName: "gobackward")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Nudge Backward (⌥←)")

            Button {
                state.resetScroll()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Reset to Top (⌥R)")

            Divider()
                .frame(height: 14)
                .overlay(Color.white.opacity(0.2))

            // Speed Control
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.needle")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { state.settings.wordsPerMinute },
                        set: { state.settings.wordsPerMinute = $0 }
                    ),
                    in: PrompterSettings.wpmRange,
                    step: 5
                )
                .frame(width: 88)
                .controlSize(.mini)
                Text("\(Int(state.settings.wordsPerMinute)) wpm")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 50, alignment: .leading)
            }
            .help("Scroll Speed (⌥↑ / ⌥↓)")

            Spacer()

            // Quick Opacity Slider
            HStack(spacing: 4) {
                Image(systemName: "circle.lefthalf.filled")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Slider(
                    value: Binding(
                        get: { state.settings.backgroundOpacity },
                        set: { state.settings.backgroundOpacity = $0 }
                    ),
                    in: PrompterSettings.backgroundOpacityRange
                )
                .frame(width: 64)
                .controlSize(.mini)
            }
            .help("Background Opacity")

            // Ghost Mode Toggle
            Button {
                state.toggleClickThrough()
            } label: {
                Image(systemName: "hand.raised.slash")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Enable Click-Through Ghost Mode (⌥G)")

            // Appearance & Hotkeys Popover
            Button {
                showAppearancePopover.toggle()
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12))
            }
            .buttonStyle(HUDIconButtonStyle())
            .help("Typography, Reading Guide & Shortcuts")
            .popover(isPresented: $showAppearancePopover, arrowEdge: .bottom) {
                appearancePopoverContent
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.0), Color.black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var appearancePopoverContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Prompter Appearance")
                .font(.headline)

            labeledSlider(
                title: "Font Size",
                valueLabel: "\(Int(state.settings.fontSize)) pt",
                value: Binding(
                    get: { state.settings.fontSize },
                    set: { state.settings.fontSize = $0 }
                ),
                range: PrompterSettings.fontSizeRange
            )

            labeledSlider(
                title: "Line Spacing",
                valueLabel: "\(Int(state.settings.lineSpacing)) pt",
                value: Binding(
                    get: { state.settings.lineSpacing },
                    set: { state.settings.lineSpacing = $0 }
                ),
                range: PrompterSettings.lineSpacingRange
            )

            labeledSlider(
                title: "Side Margins",
                valueLabel: "\(Int(state.settings.horizontalPadding)) pt",
                value: Binding(
                    get: { state.settings.horizontalPadding },
                    set: { state.settings.horizontalPadding = $0 }
                ),
                range: PrompterSettings.horizontalPaddingRange
            )

            labeledSlider(
                title: "Text Brightness",
                valueLabel: "\(Int(state.settings.textOpacity * 100))%",
                value: Binding(
                    get: { state.settings.textOpacity },
                    set: { state.settings.textOpacity = $0 }
                ),
                range: PrompterSettings.textOpacityRange
            )

            Divider()

            Toggle("Reading Guide Line", isOn: Binding(
                get: { state.settings.showReadingGuide },
                set: { state.settings.showReadingGuide = $0 }
            ))
            Toggle("Hide from Zoom Screen Share", isOn: Binding(
                get: { state.settings.hideFromScreenShare },
                set: { state.settings.hideFromScreenShare = $0 }
            ))
            Toggle("Mirror Horizontally", isOn: Binding(
                get: { state.settings.mirrorHorizontally },
                set: { state.settings.mirrorHorizontally = $0 }
            ))

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("Global Hotkeys (work over Zoom)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                hotkeyRow("⌥ Space", "Play / Pause")
                hotkeyRow("⌥ ↑ / ↓", "Speed Up / Down")
                hotkeyRow("⌥ ← / →", "Nudge One Line Back / Forward")
                hotkeyRow("⌥ ⇧ ← / →", "Jump One Page Back / Forward")
                hotkeyRow("⌥ R", "Reset to Top")
                hotkeyRow("⌥ G", "Toggle Ghost Click-Through")
                hotkeyRow("⌥ H", "Show / Hide Overlay")
            }
        }
        .padding(14)
        .frame(width: 260)
    }

    private func labeledSlider(
        title: String,
        valueLabel: String,
        value: Binding<Double>,
        range: ClosedRange<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(title).font(.caption)
                Spacer()
                Text(valueLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .controlSize(.small)
        }
    }

    private func hotkeyRow(_ keys: String, _ label: String) -> some View {
        HStack {
            Text(keys)
                .font(.caption2.monospaced())
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 4))
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

private struct HUDIconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.white.opacity(configuration.isPressed ? 0.5 : 0.9))
            .frame(width: 24, height: 24)
            .background(Color.white.opacity(configuration.isPressed ? 0.22 : 0.1), in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct ContentHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Captures local scroll-wheel / trackpad gestures over the floating panel without blocking clicks.
private struct ScrollWheelCaptureView: NSViewRepresentable {
    let onScroll: (CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onScroll: onScroll)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onScroll = onScroll
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator {
        var onScroll: (CGFloat) -> Void
        private weak var targetView: NSView?
        private var monitor: Any?

        init(onScroll: @escaping (CGFloat) -> Void) {
            self.onScroll = onScroll
        }

        func attach(to view: NSView) {
            self.targetView = view
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self,
                      let view = self.targetView,
                      let window = view.window,
                      event.window === window else {
                    return event
                }
                let delta = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 12
                self.onScroll(delta)
                return nil
            }
        }

        func detach() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}
