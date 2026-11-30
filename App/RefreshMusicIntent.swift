import ActivityKit
import AppIntents
import MediaPlayer

struct RefreshMusicIntent: AppIntent {
    static let title: LocalizedStringResource = "Refresh Apple Music cues"
    static var supportedModes: IntentModes { .background }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let activity = Activity<LyricActivity>.activities.first(where: { $0.content.state.music != nil }),
              let target = activity.content.state.music else {
            return .result(dialog: "First sync a track in CarLyrics.")
        }
        guard MPMediaLibrary.authorizationStatus() == .authorized else {
            return .result(dialog: "Allow Media and Apple Music access in Settings.")
        }
        guard var cue = MusicCueReader().cue(for: target) else {
            return .result(dialog: "Music timing is unavailable.")
        }
        cue.followsSampledCue = cue.followsSampledCue ?? activity.content.state.followsSampledCue
        await activity.update(.init(state: cue, staleDate: nil))
        switch cue.music?.status {
        case "Playing", "Paused": return .result(dialog: "Refreshed the current cue.")
        case "Track changed": return .result(dialog: "The track changed. Sync the new track in CarLyrics.")
        default: return .result(dialog: "Music timing is unavailable.")
        }
    }
}

struct CarLyricsShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartCarPlayLyrics(), phrases: ["Start \(.applicationName)"], shortTitle: "Start CarPlay Lyrics", systemImageName: "play.fill")
        AppShortcut(intent: StopCarPlayLyrics(), phrases: ["Stop \(.applicationName)"], shortTitle: "Stop CarPlay Lyrics", systemImageName: "stop.fill")
        AppShortcut(intent: RefreshMusicIntent(), phrases: ["Refresh \(.applicationName)"], shortTitle: "Refresh cues", systemImageName: "arrow.clockwise")
    }
}

struct StartCarPlayLyrics: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start CarPlay Lyrics"
    static var supportedModes: IntentModes { .background }
    @MainActor func perform() async throws -> some IntentResult {
        try await LyricsSession.shared.startFromCarPlay()
        return .result()
    }
}

struct StopCarPlayLyrics: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop CarPlay Lyrics"
    static var supportedModes: IntentModes { .background }
    @MainActor func perform() async throws -> some IntentResult {
        await LyricsSession.shared.stop()
        return .result()
    }
}
