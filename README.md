# CarLyrics — CarPlay feasibility spike

Personal prototype, iOS 26+, SwiftUI / ActivityKit / WidgetKit. Uses original test cues. Apple Music synchronization reads playback through the system music player. This is not a native CarPlay audio app.

## Setup

On macOS with Xcode 26 or newer and Homebrew:

```sh
brew install xcodegen
xcodegen generate
open CarLyrics.xcodeproj
```

Select your Personal Team in Signing & Capabilities for both targets; ensure the widget bundle ID is a child of the app bundle ID. Select your iPhone, enable Developer Mode if prompted, build and run. Free provisioning expires after seven days.

## Parked test protocol

1. Connect the iPhone and open CarPlay Dashboard. Tap **Start timed demo** in CarLyrics and switch straight to Music. The timer on the Dashboard shows how far the demo has progressed.
2. Watch the bold middle line change at 0:12, 0:24, 0:36 and 0:48. The final line, “We watch the clouds drift by”, stays visible. **Restart timed demo** starts a fresh pass. **Next line** skips ahead and schedules the remaining cues.
3. Repeat the test with the phone locked. Record timing, legibility, and whether the display was Device Hub CarPlay Simulator or a parked vehicle. Tap **End demo** to dismiss the activity.

No entitlement for a native CarPlay app is requested. Availability, layout, and update cadence are controlled by iOS. Use only while parked or for passenger viewing. Do not pursue fake background audio or private APIs.

## Next steps

Verify the fixed timed demo on a parked vehicle. Reliable synchronization after external playback changes remains open. Apple does not guarantee arbitrary high-frequency updates. MusicKit capability eligibility and Spotify developer access are separate checks.

References: https://developer.apple.com/carplay/ and https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities

## Validation status

On November 30, 2026, the foreground demo displayed all three lines in CarPlay Simulator using a USB-connected iPhone 17 Pro. Auto advance stopped when the tester switched to Music.

The timed test sends one start date to ActivityKit. The widget lays out the five demo cues in advance and reveals each card using a system-rendered timed progress view as a mask. In iOS 27.2 Simulator, screenshots of Notification Center showed the bold line advancing through the last four cues after switching from CarLyrics to Settings. This test uses a fixed song clock. Synchronizing with real playback, handling pause or seek, and verifying the timed test in a parked vehicle remain open.

On the same physical iPhone, the tester reported another freeze with the four-second build. A subsequent diagnostic run started the scheduled activity, brought Apple Music to the foreground after three seconds, and displayed elapsed time on the Dashboard. With music playing, the highlighted line was “The morning paints the sky” at 0:09, “A quiet road unfolds” at 0:14, and “The sunlight finds the sea” at 0:29. This establishes a working scheduled path in Device Hub with the unlocked phone. The earlier freeze's cause remains unknown. The current build makes this 12-second schedule the default and removes the foreground timer.

In two follow-up runs on November 30, direct captures from the iPhone’s CarPlay display showed all five scheduled lines. In the first run, UI automation tapped **Start timed demo** and opened Music. Dashboard samples at 0:04, 0:13, 0:26, 0:38 and 0:48 showed the five successive highlights. XCTest also classified CarLyrics as foreground while Music was foreground, so that process-state assertion failed. In the second run, Device Hub locked the phone after Music opened. The device reported that a passcode was required before each of the five captured frames (0:11, 0:19, 0:28, 0:41 and 0:48). The Dashboard advanced through the final line while the phone stayed locked. These runs used CarPlay Simulator and the fixed demo clock.

## Apple Music synchronization experiment · 2026-11-30

Play or pause a track in Music, open CarLyrics, and tap **Sync current Apple Music track**. Grant Media & Apple Music access. The app reads the current song, duration, player state and elapsed time using the system music player. It assigns the five original cues to equal fifths of the track. A playing sample starts the Dashboard clock at the sampled position. A paused sample displays a fixed cue. The app listens for player notifications and samples position while it can execute. If it observes a different song, it clears the old cues and shows **Track changed**. Tap Sync again to select the new song.

The physical iPhone 17 Pro successfully read a 2:44 song paused at 2:17 under Personal Team signing. With Music in front, the Dashboard advanced to the second cue during continuous playback. External playback changes exposed a limitation:

| Action in Music | Captured Dashboard result |
| --- | --- |
| Pause at 0:45 | The original clock continued to 0:53. |
| Resume | The card continued on its original clock without correcting the pause offset. |
| Seek to 2:29 | The card still showed 1:10. |
| Change track | The old title remained until CarLyrics returned to the foreground and showed **Track changed**. |

In a separate passcode-locked run, CarPlay’s player paused at 1:30 and accepted a seek back to 0:23. After resuming, the Dashboard showed 1:52. On skipping tracks, the Music artwork changed while the card still displayed the previous title. The actual player position and the independently advancing Dashboard clock can diverge. Reopening CarLyrics refreshes its sample. These tests used Device Hub CarPlay Simulator and original cues; a parked vehicle test is pending.

[Apple system music player documentation](https://developer.apple.com/documentation/mediaplayer/mpmusicplayercontroller/systemmusicplayer)

### Background refresh experiment

After syncing a track, open Shortcuts → CarLyrics → **Refresh cues**, or ask Siri to “Refresh CarLyrics.” The action requests background execution, samples the pinned track again and updates the existing Live Activity. A different song produces **Track changed**. A playback control in Music by itself does not invoke the shortcut.

On November 30, an unlocked physical iPhone drove the Mac CarPlay Simulator. In the first run, a paused seek from 0:00 to 0:39 updated the Dashboard before the shortcut ran. In the controlled repeat, XCTest terminated CarLyrics after the initial sync, leaving its Live Activity visible. Music reported 0:39 after the seek while the Dashboard still showed **Paused · 0:00**. Tapping **Refresh cues** in Shortcuts updated the card to **Paused · 0:39** and highlighted “A quiet road unfolds.” Music confirmed 0:39 afterward. CarLyrics stayed offscreen. This verifies an explicitly requested refresh on an unlocked phone. Siri, locked invocation, and a parked vehicle remain untested for this action.

### Drive Mode experiment

With a song loaded in Apple Music, tap **Start Drive Mode**. CarLyrics starts its music Live Activity and requests While Using location access for a coarse background location session. Precise Location is optional. The app discards the fixes. While Drive Mode is active, the music reader follows the current song across skips and checks playback once per second when iOS schedules the app. **Stop Drive Mode** ends the location session and returns to the pinned-track behavior. **End demo** also removes the card. The timed demo uses no location session.

On November 30, Drive Mode ran on the stationary physical iPhone with the Mac CarPlay Simulator. The device required its passcode during Dashboard captures. The card followed play, paused at 0:10 to match Music, resumed, and changed to the next song on skip. Holding the fast-forward control crossed a cue boundary. Music paused at 1:00 and the card showed 0:59 with the second cue highlighted. No manual refresh was used. Dragging the paused CarPlay scrubber was inconclusive: on reentering Now Playing the apparent 2:13 seek had reverted to 0:10. Long-session and parked-vehicle behavior remain unverified.

The cue-publication fix was verified in CarPlay Simulator on November 30 with Music open and the physical iPhone locked. After resuming a 2:44 track from 1:18, uninterrupted playback showed “The sunlight finds the sea” at 1:21, “A new horizon glows” at 1:43, and “We watch the clouds drift by” at 2:16 in the bold middle position. The device required its passcode at each capture. No seek, skip, foreground return, or manual sync occurred between samples.

### Importing timed lyrics

Start Drive Mode with a song loaded in Apple Music. Tap **Import lyrics for this song** and select a UTF-8 LRC file from Files. CarLyrics associates it with the song shown when the picker opened and reuses it on subsequent plays. To replace it, import another file for the same song. Songs without an import keep their five demo cues.

The included [timing test](Examples/CarLyrics-test.lrc) uses original text at irregular timestamps. Start the song at zero: the first line appears at 0:02, the second at 0:06.5 and the third at 0:11, subject to player sampling and Dashboard refresh. These are test lines independent of any recording. For a sung performance, import a file timed to that recording.

### Personal lyrics cache

With Drive Mode or music sync active, a song uses its imported LRC first, then the downloaded copy on this iPhone. On a miss CarLyrics sends the title, artist, album (when available) and duration to LRCLIB. A successful timed result is written atomically to Application Support and reused on later plays, including offline. **Cached lyrics · LRCLIB** identifies a saved result. Failed lookups and results without timed lines leave the demo cues available and do not create a persistent cache entry. Music streaming itself may still need a connection.

### One-time CarPlay automation setup

In iPhone Shortcuts, create a personal automation for **CarPlay → Connects**, select **Run Immediately**, and choose the CarLyrics action **Start CarPlay Lyrics**. Create a second automation for **Disconnects** with **Stop CarPlay Lyrics**. Run the manual Drive Mode once first to grant Music and location access.

Start creates or reuses a lyrics card that waits for playback. The session reads Apple Music and loads timed lyrics without requiring the CarLyrics screen to be open. Stop ends the card, cancels polling and lyric lookup, and stops the location session. Automatic execution while locked depends on iOS granting background runtime; a successful manual start followed by locking does not verify a locked reconnect.
