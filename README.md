# Frames

A small, local-first macOS menu-bar app for screenshots and screen recordings. Built independently with SwiftUI and public Apple APIs.

## Requirements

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

This is not a notarized distribution build. Signing, notarization, a unique public bundle identifier, and release automation are future work.

### If macOS refuses to launch it

A valid ad-hoc signature does not guarantee that local security policy permits execution. On the initial development machine, the release build and signature verification passed, but launching was terminated by macOS with `AppleSystemPolicy: Security policy would not allow process`. The UI and actual capture flows have therefore **not yet been smoke-tested**.

Use an approved developer-signing workflow, or build/test on a personal Mac where local development is permitted. Do not disable Gatekeeper, endpoint protection, or other device security controls. Do not use an employer signing identity for a personal release without authorization.

## Capture

| Action | How | Output |
| --- | --- | --- |
| Region screenshot | Menu or **⌥⌘3**, then drag | PNG in `~/Pictures/Frames` |
| Window screenshot | Menu, then click a window | PNG in `~/Pictures/Frames` |
| Record a screen/window | Menu or **⌥⌘5**, then choose in the macOS picker | MP4 in `~/Movies/Frames` |
| Stop recording | Menu → Stop & save, **⌥⌘5**, or macOS sharing controls | Finalized MP4 |

- Escape cancels screenshot selection or the recording picker.
- Screenshots are also copied to the clipboard by default; this is optional.
- System audio and microphone recording are separately opt-in and off by default. Choices persist between launches.
- Recordings use H.264, SDR, up to 30 fps, aspect-preserving downscaling to fit a 4K landscape or portrait frame, and include the pointer.
- A recording starts after you confirm a source in the system picker; there is no countdown.
- While recording, the menu icon changes to a record symbol and the panel shows elapsed time.
- Wait for **Recording saved** before quitting or opening the MP4.
- The menu can open the most recent capture from the current session, reveal it in Finder, or open either capture folder.
- Only one capture can run at a time. The app blocks normal quitting during capture/finalization; force-quit or power loss can still leave incomplete files.
- If a shortcut conflicts with another app, use the menu. Shortcuts are fixed in this first version.

## Permissions and privacy

Screenshots use the macOS `/usr/sbin/screencapture` utility and require Screen & System Audio Recording permission. On first use, follow the system prompt. The **Permissions** button opens the corresponding System Settings page. Quit/reopen Frames if macOS requests it. Videos use ScreenCaptureKit and its system-owned content-sharing picker. Microphone permission is requested only when you start a recording with microphone audio enabled. No Accessibility permission is needed.

Frames has no networking, analytics, upload service, or capture history database. Files are written directly into the two folders above with timestamped, UUID-suffixed names. Failed recordings are not automatically deleted: partial files may be recoverable. Nothing is automatically redacted. Full-display recordings can include notifications and sensitive windows; prefer window recording for privacy.

Clipboard contents may be visible to other local apps, clipboard managers, or Universal Clipboard. Likewise, your own OS/cloud backup configuration may sync capture folders; “local-first” describes what Frames itself does, not those services. Disable clipboard copying when appropriate.

## Development

```sh
swift build
swift test
CONFIGURATION=debug ./scripts/build-app.sh
```

- `Sources/Frames`: SwiftUI menu UI, AppKit clipboard/files, Carbon hotkeys, ScreenCaptureKit recording, screenshot subprocess.
- `Sources/CaptureCore`: capture destinations, unique filenames, safe video dimensions.
- `Tests/CaptureCoreTests`: unit tests that do not access the screen, microphone, or real capture folders.
- `docs/TESTING.md`: permission and interactive recording checks.

Automated unit tests do **not** validate real screen capture, audio, or MP4 playback. Those require interactive testing on a Mac.

## Scope of v0.1

No annotations, blur/redaction, video trimming, region video recording, camera overlay, login item, cloud sharing, or configurable hotkeys yet. Screenshot editing can be done in Preview and video trimming in QuickTime.

## License

This is an early public prototype. No license has been assigned yet; public visibility alone does not grant permission to reuse, modify, or redistribute the code. An open-source license can be added after ownership and licensing are confirmed.

Do not contribute employer code, internal assets, captures of confidential work, or credentials.
