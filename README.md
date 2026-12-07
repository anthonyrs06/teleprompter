# Teleprompt

A native macOS teleprompter that floats under your laptop camera while you present on Zoom, Google Meet, or Google Slides. It can be hidden from screen sharing, so you can read your script while others only see your slides.

## Features

- **Floating overlay** – a translucent window that stays on top, including over full-screen apps and Spaces. Snap it directly under your webcam with one click.
- **Hidden from screen share** – on by default. Uses macOS screen-capture protection, so the overlay doesn't appear when you share your screen.
- **Smooth auto-scroll** – set reading speed in words per minute, then pause, resume, reset, or nudge at any time.
- **Works alongside slides** – teleprompter controls use Option-key shortcuts, so arrow keys and the clicker still advance your slides.
- **Ghost Mode** – click-through mode lets you click Zoom or slide controls through the overlay.
- **Script Studio** – paste or type scripts, keep several saved, filter them, and see word count and estimated read time.
- **Cue formatting** – `[PAUSE]`, `[SMILE]`, `**bold**` emphasis, and `---` section dividers. See [Script format](#script-format).
- **Local only** – scripts and settings are stored on your Mac. Nothing is uploaded.

## Requirements

- macOS 14 (Sonoma) or later
- Swift 6 toolchain (Xcode 16 or later, or the Xcode Command Line Tools)

No Zoom app, plugin, or account is needed. No Accessibility or Screen Recording permission is required.

## Build and run

```sh
git clone https://github.com/anthonyrs06/teleprompter.git
cd teleprompter
./scripts/run.sh
```

`scripts/run.sh` builds `build/Teleprompt.app` and launches it. To build without launching, run `./scripts/build-app.sh`. To install, copy the app to Applications:

```sh
cp -R build/Teleprompt.app /Applications/
```

To quit, choose **Quit Teleprompt** from the menu bar icon.

## Usage

1. Open **Script Studio** (it opens at launch). Create a script or paste your talk track.
2. Press **⌘↩** (Present) to show the overlay under your camera and start scrolling.
3. Share your screen or slides in Zoom. The overlay stays hidden from the share.
4. Control the script with the hotkeys below while your slides keep their normal keys.

### Hotkeys

These work system-wide, including while Zoom or Google Slides is in front.

| Action | Shortcut |
|---|---|
| Play / pause scrolling | `⌥ Space` |
| Speed up / slow down (±15 WPM) | `⌥ ↑` / `⌥ ↓` |
| Nudge one line back / forward | `⌥ ←` / `⌥ →` |
| Jump one page back / forward | `⌥ ⇧ ←` / `⌥ ⇧ →` |
| Reset to top | `⌥ R` |
| Toggle Ghost Mode (click-through) | `⌥ G` |
| Show / hide overlay | `⌥ H` |

Plain arrow keys, `Space`, and Page Up/Down are not registered, so they stay with your presentation app.

## Script format

Scripts are plain text. Each line is one paragraph, and blank lines add spacing.

| Write | Shows as |
|---|---|
| `[PAUSE]`, `[SMILE]`, `[SLIDE 3]` | A cyan stage cue badge (not counted in the word count) |
| `**key point**` | Bold, highlighted text |
| A line with only `---` | A section divider |

Headings (`#`), bullet lists, and single `*italics*` are shown as literal characters, so avoid them.

## Development

```sh
swift test            # run unit tests for the core engine, parser, and storage
./scripts/build-app.sh
```

Project layout:

```
Sources/TelepromptCore/   Pure Swift: scroll engine, state, cue parser, storage
Sources/TelepromptApp/    AppKit/SwiftUI: overlay panel, editor, menu bar, hotkeys
Tests/TelepromptCoreTests/ Unit tests for TelepromptCore
scripts/                   Build and run helpers
```

## Notes and limitations

- The app is built locally and is **not code-signed or notarized**. If you copy it to another Mac, macOS may block the first launch. Right-click the app and choose **Open**, or rebuild it on that Mac.
- Hiding from screen share relies on macOS window-capture protection. Check it with a test call before a real presentation, since it depends on the capture method the meeting app uses.
- Scripts and settings are stored in `~/Library/Application Support/Teleprompt/`.

## License

MIT. See [LICENSE](LICENSE).
