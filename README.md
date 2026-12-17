# Frames

A small, local-first macOS menu-bar app for screenshots and screen recordings. Built independently with SwiftUI and public Apple APIs, licensed under MIT.

The capture panel has separate **Capture** and **Record** grids for area, window, and screen actions, plus a recent-captures strip with drag-and-drop. This is an early prototype: it builds and has automated tests, but interactive capture, playback, and audio validation are still pending.

## Download (preview)

**[Download Frames 0.2.0 for Apple Silicon](https://github.com/hareshgoyal06/frames/releases/download/v0.2.0/Frames-0.2.0-arm64.dmg)** · [Release notes and checksum](https://github.com/hareshgoyal06/frames/releases/tag/v0.2.0)

Requires **macOS 15+** and an **Apple Silicon Mac** (M-series). Open the DMG, drag Frames into Applications, eject the disk image, and open Frames from Applications. No Xcode or Terminal is required to use the packaged app. This release does not include an Intel build.

**This is an ad-hoc-signed, non-notarized prerelease.** macOS or managed-device policy may block it. A DMG does not resolve the existing signing/security-policy blocker, and interactive UI/capture/audio testing is still pending. See [installation notes](docs/INSTALL.txt); do not disable system security controls.

## Build requirements

- macOS 15 Sequoia or later
- Xcode 16 or later with the Swift 6 toolchain selected (`xcode-select -p`)
- No third-party packages, accounts, API keys, or server

## Build and run

```sh
./scripts/build-app.sh
open build/Frames.app
```

Look for the **viewfinder icon in the menu bar**. There is no Dock icon or main window. Run the app bundle, not `swift run`, so macOS can associate permissions with Frames. Optionally copy the bundle to `~/Applications` before granting permissions; keep a single installed copy and quit it before rebuilding.

The build script ad-hoc signs the app for local development. Rebuilding may cause macOS to request permissions again. To use your own signing certificate:

```sh
SIGNING_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/build-app.sh
```

This is not a notarized distribution build. Developer ID signing, notarization, a unique public bundle identifier, Intel/universal release artifacts, and release automation are future work.

### Package a DMG

```sh
./scripts/package-dmg.sh
```

This rebuilds the release app for the local build architecture, stages it with an Applications shortcut, installation notes, and MIT license, then creates and verifies `build/Frames-<version>-<architecture>.dmg` and a SHA-256 checksum. It does not perform notarization. DMGs are attached to GitHub Releases, not committed into the source repository.

### If macOS refuses to launch it

A valid ad-hoc signature does not guarantee that local security policy permits execution. On the initial development machine, the release build and signature verification passed, but launching was terminated by macOS with `AppleSystemPolicy: Security policy would not allow process`. The UI and actual capture flows have therefore **not yet been smoke-tested**.

Use an approved developer-signing workflow, or build/test on a personal Mac where local development is permitted. Do not disable Gatekeeper, endpoint protection, or other device security controls. Do not use an employer signing identity for a personal release without authorization.

## Capture

| Action | How | Output |
| --- | --- | --- |
| Region screenshot | Menu or **⌥⌘3**, then drag | PNG in `~/Pictures/Frames` |
| Window screenshot | Capture → Window, then click a window | PNG in `~/Pictures/Frames` |
| Screen screenshot | Capture → Screen, then click a display | PNG in `~/Pictures/Frames` |
| Record an area | Record → Area, then drag on one display | MP4 in `~/Movies/Frames` |
| Record a window | Record → Window, then choose in the macOS picker | MP4 in `~/Movies/Frames` |
| Record a screen | Record → Screen, then choose in the macOS picker | MP4 in `~/Movies/Frames` |
| Choose screen/window recording | **⌥⌘5**, then choose in the macOS picker | MP4 in `~/Movies/Frames` |
| Stop recording | Menu → Stop & save, **⌥⌘5**, or macOS sharing controls | Finalized MP4 |

- Escape cancels screenshot selection, the area overlay, or the recording picker. Display-layout changes cancel the custom selection overlay.
- Area recording is confined to one display. Drag at least 8×8 logical points; releasing starts recording. It records a fixed rectangle, not a moving window.
- Screenshots are also copied to the clipboard by default; this is optional.
- System audio and microphone recording are separately opt-in and off by default. Choices persist between launches.
- Recordings use H.264, SDR, up to 30 fps, aspect-preserving downscaling to fit a 4K landscape or portrait frame, and include the pointer.
- A recording starts after you confirm a source in the system picker; there is no countdown.
- While recording, the menu icon changes to a record symbol and the panel shows elapsed time.
- Wait for **Recording saved** before quitting or opening the MP4.
- Recent captures persist across launches. Click a card to open it, drag it into another app, or right-click to reveal/copy the file. Videos have duration badges.
- **Show all** opens a gallery of up to 60 completed captures. Deleted files disappear on refresh; incomplete recordings never enter the gallery.
- The gear menu controls clipboard copying and preview visibility, opens screen-recording permissions, and can clear recent history without deleting capture files.
- Only one capture can run at a time. The app blocks normal quitting during capture/finalization; force-quit or power loss can still leave incomplete files.
- If a shortcut conflicts with another app, use the menu. Shortcuts are fixed in this first version.

## Permissions and privacy

Area/window screenshots use the macOS `/usr/sbin/screencapture` utility. Full-screen screenshots and all video recording use ScreenCaptureKit. Screenshots and area recording require Screen & System Audio Recording permission. On first use, follow the system prompt; **Settings → Screen recording permissions** opens the corresponding page. Quit/reopen Frames if macOS requests it. Window/screen video recording uses the system-owned content-sharing picker. Microphone permission is requested only when you start a recording with microphone audio enabled. No Accessibility permission is needed.

Frames has no networking, analytics, or upload service. Capture files are written directly into the two folders above with timestamped, UUID-suffixed names. A small local manifest at `~/Library/Application Support/Frames/captures.json` stores paths, capture types, dates, and video durations for up to 60 completed captures. Thumbnails are generated locally through macOS Quick Look; Frames does not write its own thumbnail cache. Disable previews or clear the recent list from Settings when appropriate.

Only captures completed by the history-enabled version are indexed; older/untracked files remain accessible in Finder. Failed recordings are not automatically deleted: partial files may be recoverable. If the stream stops but no finalization callback arrives within 30 seconds, Frames reports an error rather than claiming the video was saved. Nothing is automatically redacted. Full-display recordings can include notifications and sensitive windows; prefer window recording for privacy.

Clipboard contents may be visible to other local apps, clipboard managers, or Universal Clipboard. Likewise, your own OS/cloud backup configuration may sync capture folders; “local-first” describes what Frames itself does, not those services. Disable clipboard copying when appropriate.

## Development

```sh
swift build
swift test
CONFIGURATION=debug ./scripts/build-app.sh
```

- `Sources/Frames`: SwiftUI capture panel/gallery, AppKit region selection, clipboard/files, Carbon hotkeys, ScreenCaptureKit recording, screenshot subprocess.
- `Sources/CaptureCore`: capture destinations, unique filenames, safe video dimensions, coordinate conversion, recording completion rules, and persistent history.
- `Tests/CaptureCoreTests`: tests for geometry, file handling, history, and recording finalization/error ordering. They do not access the screen, microphone, or real capture folders.
- `docs/TESTING.md`: permission and interactive recording checks.

Automated unit tests do **not** validate real screen capture, audio, or MP4 playback. Those require interactive testing on a Mac.

## Scope of v0.2

Area/window/screen screenshots and recordings, optional system/microphone audio, and a persistent recent-capture gallery are implemented. There are no placeholder buttons for unsupported actions.

Scrolling screenshots, standalone audio recording, pause/resume, agent walkthroughs, annotations, blur/redaction, video trimming, camera overlay, login items, cloud sharing, and configurable hotkeys are not implemented. Screenshot editing can be done in Preview and video trimming in QuickTime.

## License

[MIT](LICENSE) — Copyright (c) 2026 hareshgoyal06. The license is also included in built app bundles.

Do not contribute employer code, internal assets, captures of confidential work, or credentials.
