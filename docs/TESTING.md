# Manual acceptance checklist

Use a harmless test window, not confidential work. Build and launch the `.app` first. Automated tests cover only pure file/dimension helpers.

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

## Recording
- [ ] Record a harmless window for 5–10 seconds, stop via menu, and play the MP4 in QuickTime.
- [ ] Repeat for a full display; confirm pointer visibility and correct aspect ratio.
- [ ] Start/stop with ⌥⌘5 and then repeat multiple recordings; old callbacks do not affect new recordings.
- [ ] Stop using macOS sharing controls: wait for finalization, verify the clip, and start another recording.
- [ ] Test all four audio combinations: neither, system only, microphone only, both. Check actual audible output.
- [ ] Test a portrait monitor, ultrawide monitor, small window, and resizing a recorded window.
- [ ] Confirm the recording indicator and timer remain usable when the panel is reopened.
- [ ] Try a very short clip, source-window closure, display disconnection, and sleep/wake. No indefinite busy state or continued capture after failure.
- [ ] Low-disk/write errors show an error; incomplete recordings are not offered as successful captures. Use a disposable test account/volume; do not fill the real disk.
- [ ] The Quit button is unavailable during recording/saving. System-requested normal quit is refused until capture finishes.

## Local files and preferences
- [ ] Open last capture, Show in Finder, and both capture folders work.
- [ ] Audio/clipboard preferences survive quit/relaunch.
- [ ] Captures have distinct filenames even when created within one second.
- [ ] A second app launch does not create conflicting hotkey/capture sessions.
- [ ] Rebuilding/replacing the ad-hoc signed bundle has documented permission behavior.

Do not mark a checkbox complete without exercising it interactively.
