import ActivityKit
import Combine
import MediaPlayer

@MainActor
final class LyricsSession: ObservableObject {
    static let shared = LyricsSession()
    @Published var activity: Activity<LyricActivity>?
    @Published var index = 0
    @Published var updating = false
    @Published var message = "Ready"
    @Published var scheduledStart: Date?
    private var reader: MusicCueReader?
    @Published var musicCue: LyricActivity.ContentState?
    let drive = DriveMode()
    @Published var followingMusic = false
    @Published var lookupStatus = ""
    private var polling: Task<Void, Never>?
    private var lookup: Task<Void, Never>?
    private var lookupID: String?
    private var waitingForPlay = false

    private init() {
        activity = Activity<LyricActivity>.activities.first
        if let state = activity?.content.state {
            musicCue = state.music == nil ? nil : state
            scheduledStart = state.scheduledStart
            index = DemoLyrics.lines.firstIndex(of: state.current) ?? 0
            if state.music != nil && MPMediaLibrary.authorizationStatus() == .authorized { startPolling() }
        }
    }

    private func updateLookup(_ track: MusicCueSource) {
        guard lookupID != track.id else { return }
        lookup?.cancel()
        lookupID = track.id
        lookupStatus = "Checking lyrics…"
        lookup = Task {
            do {
                let status = try await LyricLookup.load(track, library: .shared)
                if !Task.isCancelled { lookupStatus = status }
            } catch {
                if !Task.isCancelled { lookupStatus = "Lyrics lookup unavailable · demo cues" }
            }
        }
    }

    private func startPolling() {
        followingMusic = true
        guard polling == nil else { return }
        let source = reader ?? MusicCueReader()
        reader = source
        source.begin()
        polling = Task {
            while !Task.isCancelled {
                await refreshMusic()
                let fast = musicCue?.music.map {
                    $0.status == "Playing" && LocalLyricLibrary.shared.lyrics(for: $0.id) != nil
                } ?? false
                try? await Task.sleep(for: .milliseconds(fast ? 250 : 1000))
            }
        }
    }

    private func stopPolling() {
        polling?.cancel()
        if polling != nil { reader?.end() }
        polling = nil
        lookup?.cancel()
        lookup = nil
        lookupID = nil
        lookupStatus = ""
        waitingForPlay = false
    }

    func startFromCarPlay() async throws {
        guard MPMediaLibrary.authorizationStatus() == .authorized,
              drive.hasLocationPermission else { throw SessionError.permission }
        if followingMusic && drive.isActive { return }
        guard !updating else { throw SessionError.busy }
        updating = true
        defer { updating = false }
        let state = LyricActivity.ContentState(previous: "", current: "Waiting for Apple Music", next: "")
        let content = ActivityContent(state: state, staleDate: nil)
        if let activity { await activity.update(content) }
        else { activity = try Activity.request(attributes: LyricActivity(title: "CarLyrics"), content: content, pushType: nil) }
        musicCue = nil
        scheduledStart = nil
        waitingForPlay = true
        message = state.current
        drive.start()
        startPolling()
    }
    func startMusic(driveMode: Bool = false) async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        let permission = await withCheckedContinuation { continuation in
            MPMediaLibrary.requestAuthorization { continuation.resume(returning: $0) }
        }
        guard permission == .authorized else { message = "Allow Media & Apple Music access in Settings."; return }
        let source = reader ?? MusicCueReader()
        guard let cue = source.cue(for: nil) else {
            message = "Play a song in Apple Music, then tap Sync again."
            return
        }
        do {
            let content = ActivityContent(state: cue, staleDate: nil)
            if let activity { await activity.update(content) }
            else { activity = try Activity.request(attributes: LyricActivity(title: "Demo"), content: content, pushType: nil) }
            waitingForPlay = false
            reader = source
            musicCue = cue
            scheduledStart = cue.scheduledStart
            startPolling()
            if driveMode { drive.start() }
            message = "After playback changes, run Refresh cues in Shortcuts or reopen CarLyrics."
        } catch { message = error.localizedDescription }
    }

    func refreshMusic() async {
        guard followingMusic, !updating, let activity else { return }
        let previous = activity.content.state
        let target = previous.music
        guard var cue = reader?.cue(for: target, followChanges: drive.isActive),
              let music = cue.music else { return }
        if waitingForPlay && music.status != "Playing" { return }
        waitingForPlay = false
        if drive.isActive { cue.followsSampledCue = true }
        updateLookup(music)
        if musicCue != previous {
            musicCue = previous
            scheduledStart = previous.scheduledStart
        }
        let drift = abs((cue.scheduledStart ?? .distantPast).timeIntervalSince(previous.scheduledStart ?? .distantPast))
        let cueChanged = cue.followsSampledCue == true &&
            (previous.current != cue.current || previous.previous != cue.previous || previous.next != cue.next)
        guard cueChanged || previous.followsSampledCue != cue.followsSampledCue ||
                target?.artist != music.artist || target?.album != music.album ||
                target?.id != music.id || previous.music?.status != music.status || drift > 1.5 ||
                (cue.scheduledStart == nil && abs(music.position - (previous.music?.position ?? 0)) > 0.5) else { return }
        updating = true
        defer { updating = false }
        await activity.update(.init(state: cue, staleDate: nil))
        musicCue = cue
        scheduledStart = cue.scheduledStart
    }

    func startTimedTest() async {
        await schedule(from: 0)
    }

    func schedule(from index: Int) async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        let startDate = Date.now.addingTimeInterval(-Double(index) * DemoLyrics.interval)
        var first = DemoLyrics.state(at: index)
        first.scheduledStart = startDate
        let firstCue = ActivityContent(state: first, staleDate: nil)
        do {
            if let activity {
                await activity.update(firstCue)
            } else {
                activity = try Activity.request(attributes: LyricActivity(title: "Demo"), content: firstCue, pushType: nil)
            }
            stopPolling()
            drive.stop()
            followingMusic = false
            musicCue = nil
            scheduledStart = startDate
            self.index = index
            message = "A new line every 12 seconds. The final line stays visible at 0:48."
        } catch { message = error.localizedDescription }
    }
    func advance() async {
        guard activity != nil else { return }
        let current = scheduledStart.map { DemoLyrics.index(at: .now, since: $0) } ?? index
        await schedule(from: (current + 1) % DemoLyrics.lines.count)
    }
    func stop() async {
        while updating {
            do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
        }
        updating = true
        defer { updating = false }
        stopPolling()
        drive.stop()
        await activity?.end(nil, dismissalPolicy: .immediate)
        followingMusic = false
        musicCue = nil
        activity = nil
        scheduledStart = nil
        message = "Activity ended"
    }
}

private enum SessionError: LocalizedError {
    case permission, busy
    var errorDescription: String? {
        switch self {
        case .permission: return "Open CarLyrics and start Drive Mode once to grant music and location access."
        case .busy: return "CarLyrics is changing sessions. Try again."
        }
    }
}
