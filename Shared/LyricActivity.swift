import ActivityKit
import Foundation

struct LyricActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var scheduledStart: Date?
        var music: MusicCueSource?
        // Optional for activities created by earlier builds.
        var followsSampledCue: Bool?
        var interval: TimeInterval { music.map { $0.duration / Double(DemoLyrics.lines.count) } ?? DemoLyrics.interval }
        var previous: String
        var current: String
        var next: String
    }
    var title: String
}

enum DemoLyrics {
    static let lines = [
        "The morning paints the sky",
        "A quiet road unfolds",
        "The sunlight finds the sea",
        "A new horizon glows",
        "We watch the clouds drift by"
    ]
    static let interval: TimeInterval = 12

    static func state(at index: Int) -> LyricActivity.ContentState {
        .init(previous: lines[(index + lines.count - 1) % lines.count],
              current: lines[index], next: lines[(index + 1) % lines.count])
    }

    static func index(at date: Date, since start: Date) -> Int {
        min(lines.count - 1, max(0, Int(date.timeIntervalSince(start) / interval)))
    }
}

struct MusicCueSource: Codable, Hashable {
    var id: String
    var title: String
    var artist: String?
    var album: String?
    var duration: TimeInterval
    var position: TimeInterval
    var status: String
}
