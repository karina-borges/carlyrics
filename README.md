# CarLyrics — CarPlay feasibility spike

Personal prototype, iOS 26+, SwiftUI / ActivityKit / WidgetKit. No backend, API keys, paid services or real lyrics. This is not a native CarPlay audio app.

## Setup

On macOS with Xcode 26 or newer and Homebrew:

```sh
brew install xcodegen
xcodegen generate
open CarLyrics.xcodeproj
```

Select your Personal Team in Signing & Capabilities for both targets; ensure the widget bundle ID is a child of the app bundle ID. Select your iPhone, enable Developer Mode if prompted, build and run. Free provisioning expires after seven days.

## Parked test protocol

1. Start demo on iPhone; confirm the Live Activity appears on lock screen.
2. Connect CarPlay and open Dashboard; check whether three lines appear in the small activity layout.
3. Tap Next line on iPhone while parked and confirm CarPlay updates. Enable automatic advance and observe updates every four seconds with app foregrounded.
4. Switch to Music, then lock the phone; record how long updates continue. A stopped timer is an expected possible outcome: iOS suspends ordinary apps. This is an experiment, not a background execution solution.
5. Tap **Start timed test**. This starts or restarts a single five-line pass. Switch straight to Music and watch the Dashboard for 20 seconds. At 4, 8, 12 and 16 seconds the bold line should advance. The final line, “We watch the clouds drift by”, stays visible. Repeat with the phone locked. Tap **End demo** to dismiss the activity.
6. Record the last visible line, truncation, timing, iOS version and display used (Device Hub CarPlay Simulator or vehicle head unit).

No entitlement for a native CarPlay app is requested. Availability, layout, and update cadence are controlled by iOS. Use only while parked or for passenger viewing. Do not pursue fake background audio or private APIs.

## Next steps

Validate real-device display and free signing before adding MusicKit, Spotify playback access and a licensed lyrics provider. Background synchronization is the main unresolved question. Apple does not guarantee arbitrary high-frequency updates. MusicKit capability eligibility and Spotify developer access are separate checks.

References: https://developer.apple.com/carplay/ and https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities

## Validation status

On November 30, 2026, the foreground demo displayed all three lines in CarPlay Simulator using a USB-connected iPhone 17 Pro. Auto advance stopped when the tester switched to Music.

The timed test sends one start date to ActivityKit. The widget lays out the five demo cues in advance and reveals each card using a system-rendered timed progress view as a mask. In iOS 27.2 Simulator, screenshots of Notification Center showed the bold line advancing through the last four cues after switching from CarLyrics to Settings. This test uses a fixed song clock. Synchronizing with real playback, handling pause or seek, and verifying the timed test in a parked vehicle remain open.
