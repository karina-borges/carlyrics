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
5. End demo. Record truncation, update latency, iOS version and head unit behavior.

No entitlement for a native CarPlay app is requested. Availability, layout, and update cadence are controlled by iOS. Use only while parked or for passenger viewing. Do not pursue fake background audio or private APIs.

## Next steps

Validate real-device display and free signing before adding MusicKit, Spotify playback access and a licensed lyrics provider. Background synchronization is the main unresolved question. Apple does not guarantee arbitrary high-frequency updates. MusicKit capability eligibility and Spotify developer access are separate checks.

References: https://developer.apple.com/carplay/ and https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities

## Validation status

Source-only scaffold; not built with Xcode or tested on a device. The generated Xcode project is not checked in; XcodeGen is required.
