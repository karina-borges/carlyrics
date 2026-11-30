import SwiftUI
import ActivityKit
import MediaPlayer
import UniformTypeIdentifiers

@main
struct CarLyricsApp: App {
    var body: some Scene { WindowGroup { DemoView() } }
}

struct DemoView: View {
    @ObservedObject private var session = LyricsSession.shared
    @ObservedObject private var drive = LyricsSession.shared.drive
    @State private var importTarget: MusicCueSource?
    @State private var pickingFile = false
    @AppStorage(LyricTiming.key) private var lyricLead = LyricTiming.defaultLead
    private var lookupTrack: MusicCueSource? {
        guard session.followingMusic, let music = session.musicCue?.music, ["Playing", "Paused"].contains(music.status) else { return nil }
        return music
    }
    @State private var importError: String?
    @Environment(\.scenePhase) private var scenePhase

    private var content: LyricActivity.ContentState { DemoLyrics.state(at: session.index) }

    @ViewBuilder
    private func preview(_ state: LyricActivity.ContentState) -> some View {
        Text(state.previous).foregroundStyle(.secondary)
        Text(state.current).font(.title2.bold())
        Text(state.next).foregroundStyle(.secondary)
    }
    var body: some View {
        VStack(spacing: 12) {
            Text("CarLyrics POC").font(.largeTitle.bold())
            if let music = session.musicCue?.music {
                Text(music.title).font(.headline)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let elapsed = max(0, session.scheduledStart.map { context.date.timeIntervalSince($0) } ?? music.position)
                    let index = min(DemoLyrics.lines.count - 1, Int(elapsed / music.duration * Double(DemoLyrics.lines.count)))
                    VStack {
                        if let musicCue = session.musicCue, music.status == "Playing" || music.status == "Paused" {
                            preview(musicCue.followsSampledCue == true ? musicCue : DemoLyrics.state(at: index))
                        }
                        Text("\(music.status) · \(Int(min(elapsed, music.duration))) / \(Int(music.duration)) s")
                    }
                }
            } else if let scheduledStart = session.scheduledStart {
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
                else { Task { await session.startMusic(driveMode: true) } }
            }.buttonStyle(.borderedProminent)
            if let issue = drive.issue {
                Text(issue).font(.footnote)
            }
            Button("Sync current Apple Music track") { Task { await session.startMusic() } }
            if let music = session.musicCue?.music, music.status == "Playing" || music.status == "Paused" {
                Button("Import lyrics for this song") {
                    importTarget = music
                    pickingFile = true
                }
            }
            if lookupTrack != nil {
                Stepper(value: $lyricLead, in: 0...3, step: 0.5) {
                    Text("Show lyrics early: \(lyricLead, specifier: "%.1f") s")
                }
            }
            Button(session.activity == nil ? "Start timed demo" : "Restart timed demo") {
                Task { await session.startTimedTest() }
            }.buttonStyle(.borderedProminent)
            Button("Next line") { Task { await session.advance() } }.disabled(session.activity == nil || session.followingMusic)
            Button("End demo") { Task { await session.stop() } }.disabled(session.activity == nil)
            Text(drive.isActive ? "Drive Mode is following Apple Music." : session.message).font(.footnote)
            Text(lookupTrack.map { track in
                let label = LocalLyricLibrary.shared.label(for: track.id)
                return label == "Original demo cues" && !session.lookupStatus.isEmpty ? session.lookupStatus : label
            } ?? "Original demo cues").font(.caption)
        }.padding().disabled(session.updating)
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.data]) { result in
            do {
                let url = try result.get()
                guard let target = importTarget else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let text = try String(contentsOf: url, encoding: .utf8)
                try LocalLyricLibrary.shared.store(text, for: target.id)
                Task { await session.refreshMusic() }
            } catch {
                if (error as NSError).code != NSUserCancelledError { importError = error.localizedDescription }
            }
        }
        .alert("Couldn’t import lyrics", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {
            Button("OK") { importError = nil }
        } message: { Text(importError ?? "") }
        .onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerPlaybackStateDidChange)) { _ in
            Task { await session.refreshMusic() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .MPMusicPlayerControllerNowPlayingItemDidChange)) { _ in
            Task { await session.refreshMusic() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await session.refreshMusic() } }
        }
        #if DEBUG
        .task {
            if CommandLine.arguments.contains("run-drive-test") { await session.startMusic(driveMode: true) }
            if CommandLine.arguments.contains("run-music-test") { await session.startMusic() }
            if CommandLine.arguments.contains("run-timed-demo") { await session.startTimedTest() }
        }
        #endif
    }
}
