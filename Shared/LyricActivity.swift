import ActivityKit

struct LyricActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var previous: String
        var current: String
        var next: String
    }
    var title: String
}
