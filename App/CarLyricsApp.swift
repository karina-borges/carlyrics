import SwiftUI
import ActivityKit
import MediaPlayer

@main
struct CarLyricsApp: App {
    var body: some Scene { WindowGroup { DemoView() } }
}

struct DemoView: View {
    @State private var activity: Activity<LyricActivity>?
    @State private var index = 0
    @State private var updating = false
    @State private var message = "Ready"
    @State private var scheduledStart: Date?
    @State private var reader: MusicCueReader?
    @State private var musicCue: LyricActivity.ContentState?
    @StateObject private var drive = DriveMode()
    @State private var followingMusic = false
    @Environment(\.scenePhase) private var scenePhase

    private var content: LyricActivity.ContentState { DemoLyrics.state(at: index) }

    @ViewBuilder
    private func preview(_ state: LyricActivity.ContentState) -> some View {
        Text(state.previous).foregroundStyle(.secondary)
        Text(state.current).font(.title2.bold())
        Text(state.next).foregroundStyle(.secondary)
    }
    var body: some View {
        VStack(spacing: 20) {
            Text("CarLyrics POC").font(.largeTitle.bold())
            if let music = musicCue?.music {
                Text(music.title).font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = max(0, scheduledStart.map { context.date.timeIntervalSince($0) } ?? music.position)
                    let index = min(DemoLyrics.lines.count - 1, Int(elapsed / music.duration * Double(DemoLyrics.lines.count)))
                    VStack {
                        if music.status == "Playing" || music.status == "Paused" { preview(DemoLyrics.state(at: index)) }
                        Text("\(music.status) · \(Int(min(elapsed, music.duration))) / \(Int(music.duration)) s")
                    }
                }
            } else if let scheduledStart {
                TimelineView(.periodic(from: scheduledStart, by: DemoLyrics.interval)) { context in
                    VStack(spacing: 20) {
                        preview(DemoLyrics.state(at: DemoLyrics.index(at: context.date, since: scheduledStart)))
                    }
                }
            } else {
                preview(content)
            }
            Button(drive.isActive ? "Stop Drive Mode" : "Start Drive Mode") {
                if drive.isActive { drive.stop() }
                else { Task { await startMusic(driveMode: true) } }
            }.buttonStyle(.borderedProminent)
            if let issue = drive.issue {
                Text(issue).font(.footnote)
            }
            Button("Sync current Apple Music track") { Task { await startMusic() } }
            Button(activity == nil ? "Start timed demo" : "Restart timed demo") {
                Task { await startTimedTest() }
            }.buttonStyle(.borderedProminent)
            Button("Next line") { Task { await advance() } }.disabled(activity == nil || followingMusic)
            Button("End demo") { Task { await stop() } }.disabled(activity == nil)
            Text(drive.isActive ? "Drive Mode is following Apple Music." : message).font(.footnote)
            Text("Parked test · Original demo cues.").font(.caption)
        }.padding().disabled(updating)
        .onAppear {
            activity = Activity<LyricActivity>.activities.first
            musicCue = activity?.content.state.music == nil ? nil : activity?.content.state
            followingMusic = musicCue != nil
            scheduledStart = activity?.content.state.scheduledStart
            if followingMusic {
                message = "Original cues. After playback changes, run Refresh cues in Shortcuts or reopen CarLyrics."
            } else if scheduledStart != nil {
                message = "A new line every 12 seconds. The final line stays visible at 0:48."
            }
            if let current = activity?.content.state.current {
                index = DemoLyrics.lines.firstIndex(of: current) ?? 0
            }
        }
        .task(id: followingMusic) {
            guard followingMusic else { return }
            guard MPMediaLibrary.authorizationStatus() == .authorized else {
                message = "Allow Media & Apple Music access in Settings."
                return
            }
            let source = reader ?? MusicCueReader()
            reader = source
            source.begin()
            defer { source.end() }
            while !Task.isCancelled {
                await refreshMusic()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerPlaybackStateDidChange)) { _ in
            Task { await refreshMusic() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerNowPlayingItemDidChange)) { _ in
            Task { await refreshMusic() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshMusic() } }
        }
        #if DEBUG
        .task {
            if CommandLine.arguments.contains("run-drive-test") { await startMusic(driveMode: true) }
            if CommandLine.arguments.contains("run-music-test") { await startMusic() }
            if CommandLine.arguments.contains("run-timed-demo") { await startTimedTest() }
        }
        #endif
    }
    @MainActor private func startMusic(driveMode: Bool = false) async {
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
            reader = source
            musicCue = cue
            scheduledStart = cue.scheduledStart
            followingMusic = true
            if driveMode { drive.start() }
            message = "Original cues. After playback changes, run Refresh cues in Shortcuts or reopen CarLyrics."
        } catch { message = error.localizedDescription }
    }

    @MainActor private func refreshMusic() async {
        guard followingMusic, !updating, let activity else { return }
        let previous = activity.content.state
        guard let target = previous.music, var cue = reader?.cue(for: target, followChanges: drive.isActive),
              let music = cue.music else { return }
        cue.followsSampledCue = drive.isActive ? true : nil
        if musicCue != previous {
            musicCue = previous
            scheduledStart = previous.scheduledStart
        }
        let drift = abs((cue.scheduledStart ?? .distantPast).timeIntervalSince(previous.scheduledStart ?? .distantPast))
        let cueChanged = drive.isActive && previous.current != cue.current
        guard cueChanged || previous.followsSampledCue != cue.followsSampledCue ||
                target.id != music.id || previous.music?.status != music.status || drift > 1.5 ||
                (cue.scheduledStart == nil && abs(music.position - (previous.music?.position ?? 0)) > 0.5) else { return }
        updating = true
        defer { updating = false }
        await activity.update(.init(state: cue, staleDate: nil))
        musicCue = cue
        scheduledStart = cue.scheduledStart
    }

    @MainActor private func startTimedTest() async {
        await schedule(from: 0)
    }

    @MainActor private func schedule(from index: Int) async {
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
            drive.stop()
            followingMusic = false
            musicCue = nil
            scheduledStart = startDate
            self.index = index
            message = "A new line every 12 seconds. The final line stays visible at 0:48."
        } catch { message = error.localizedDescription }
    }
    @MainActor private func advance() async {
        guard activity != nil else { return }
        let current = scheduledStart.map { DemoLyrics.index(at: .now, since: $0) } ?? index
        await schedule(from: (current + 1) % DemoLyrics.lines.count)
    }
    @MainActor private func stop() async {
        guard !updating else { return }
        updating = true
        defer { updating = false }
        drive.stop()
        await activity?.end(nil, dismissalPolicy: .immediate)
        followingMusic = false
        musicCue = nil
        activity = nil
        scheduledStart = nil
        message = "Activity ended"
    }
}
