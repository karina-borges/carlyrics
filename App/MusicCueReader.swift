import Foundation
import MediaPlayer

@MainActor
final class MusicCueReader {
    private let player = MPMusicPlayerController.systemMusicPlayer

    func begin() { player.beginGeneratingPlaybackNotifications() }
    func end() { player.endGeneratingPlaybackNotifications() }

    func cue(for target: MusicCueSource?, followChanges: Bool = false) -> LyricActivity.ContentState? {
        guard let item = player.nowPlayingItem, let title = item.title else {
            return target.map { unavailable($0, status: "No current track") }
        }
        let id = item.playbackStoreID.isEmpty || item.playbackStoreID == "0"
            ? String(item.persistentID) + "|" + title : item.playbackStoreID
        if !followChanges, let target, target.id != id { return unavailable(target, status: "Track changed") }
        let duration = item.playbackDuration
        let position = player.currentPlaybackTime
        guard duration.isFinite, duration > 0, position.isFinite, position >= 0 else {
            return target.map { unavailable($0, status: "Timing unavailable") }
        }
        let playing = player.playbackState == .playing
        let elapsed = min(position, duration)
        let index = min(DemoLyrics.lines.count - 1, Int(elapsed / duration * Double(DemoLyrics.lines.count)))
        var state = DemoLyrics.state(at: index)
        if let lyrics = LocalLyricLibrary.shared.lyrics(for: id) {
            (state.previous, state.current, state.next) = lyrics.window(at: LyricTiming.position(elapsed, playing: playing))
            state.followsSampledCue = true
        }
        state.music = MusicCueSource(id: id, title: title, artist: item.artist, album: item.albumTitle, duration: duration, position: elapsed,
                                    status: playing ? "Playing" : "Paused")
        state.scheduledStart = playing ? Date.now.addingTimeInterval(-elapsed) : nil
        return state
    }

    private func unavailable(_ source: MusicCueSource, status: String) -> LyricActivity.ContentState {
        var music = source
        music.status = status
        return .init(music: music, previous: "", current: status, next: "")
    }
}
