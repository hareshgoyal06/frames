# Manual acceptance checklist

Use a harmless test window, not confidential work. Build and launch the `.app` first. Automated tests cover file/dimension helpers, region coordinates, recording completion rules, and history persistence—not live capture, audio, or MP4 playback.

## Quick recording acceptance test
1. Open a harmless TextEdit window with sample text.
2. Choose **Record → Area**, draw a rectangle around part of the window, and release.
3. Type/change the sample content for 5–10 seconds. Stop with **⌥⌘5**.
4. Wait for **Recording saved**. Open the new recent card in QuickTime; verify duration, moving content, and that no pixels outside the selection are present.
5. Repeat with **Record → Window** and **Record → Screen**. Test both menu stopping and the macOS recording indicator.
6. Repeat with each audio combination below. Silence is expected when both audio options are off.

## Permissions
- [ ] First screenshot requests screen capture permission and explains how to enable it. Denial leaves the app usable.
- [ ] After granting permission and restarting if needed, region/window screenshots capture the selected content.
- [ ] The recording picker opens with screen/window choices; cancellation returns to idle.
- [ ] Microphone denial shows a useful error; disabling microphone allows a silent recording.
- [ ] Revoking capture permission or closing a captured window is handled without claiming an unfinished file was saved.

## Screenshots
- [ ] Region capture via menu and ⌥⌘3 saves a readable PNG and copies the image.
- [ ] Window capture saves only the intended window without its shadow.
- [ ] Escape creates no PNG and clears the busy state.
- [ ] Disable clipboard copying: the existing clipboard is untouched.
- [ ] The app panel is absent from screenshots.
- [ ] Rapid repeated shortcuts do not create overlapping selection sessions.
- [ ] Both Retina/non-Retina and secondary display selections work.
- [ ] Capture → Screen captures only the clicked display, without the selector or gallery.
- [ ] Escape and a display disconnection dismiss all overlay windows.

## Recording
- [ ] Record a harmless window for 5–10 seconds, stop via menu, and play the MP4 in QuickTime.
- [ ] Repeat for a full display; confirm pointer visibility and correct aspect ratio.
- [ ] Area recording contains only the chosen rectangle; verify at multiple positions on Retina/non-Retina monitors and a monitor above/left of the primary.
- [ ] Drag in each direction and beyond the display edge; the result stays within the originally selected display.
- [ ] Tiny selections stay in selection mode; Escape cancels without recording.
- [ ] Disconnect a display during area selection; the app returns to idle and all overlays close.
- [ ] Start/stop with ⌥⌘5 and then repeat multiple recordings; old callbacks do not affect new recordings.
- [ ] Stop using macOS sharing controls: wait for finalization, verify the clip, and start another recording.
- [ ] Test all four audio combinations: neither, system only, microphone only, both. Check actual audible output.
- [ ] Test a portrait monitor, ultrawide monitor, small window, and resizing a recorded window.
- [ ] Confirm the recording indicator and timer remain usable when the panel is reopened.
- [ ] Try a very short clip, source-window closure, display disconnection, and sleep/wake. No indefinite busy state or continued capture after failure.
- [ ] Low-disk/write errors show an error; incomplete recordings are not offered as successful captures. Use a disposable test account/volume; do not fill the real disk.
- [ ] The Quit button is unavailable during recording/saving. System-requested normal quit is refused until capture finishes.

## Local files and preferences
- [ ] Recent cards open in Preview/QuickTime; context-menu Show in Finder/Copy file and both capture folders work.
- [ ] PNG and MP4 thumbnails render; video duration badges match playback.
- [ ] Drag a recent PNG/MP4 into a harmless Finder folder or another app; it transfers the actual file.
- [ ] Recent history survives relaunch, is newest-first, deduplicates, and caps at 60.
- [ ] Incomplete/failed recordings are not added to recent history.
- [ ] Show all opens a resizable gallery. Deleted files disappear when refreshed.
- [ ] Turning previews off hides all thumbnails in the panel and gallery; turning them on regenerates previews.
- [ ] Clear recent list removes only metadata; the PNG/MP4 files remain intact.
- [ ] Unwritable/corrupt history metadata shows a useful error without losing the underlying captures.
- [ ] Light/dark appearance, VoiceOver labels, scrolling on small displays, and disabled controls during capture remain usable.
- [ ] Audio/clipboard preferences survive quit/relaunch.
- [ ] Captures have distinct filenames even when created within one second.
- [ ] A second app launch does not create conflicting hotkey/capture sessions.
- [ ] Rebuilding/replacing the ad-hoc signed bundle has documented permission behavior.

Do not mark a checkbox complete without exercising it interactively.
