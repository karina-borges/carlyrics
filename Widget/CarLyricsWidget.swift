import ActivityKit
import SwiftUI
import WidgetKit

struct LyricLines: View {
    var state: LyricActivity.ContentState
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(state.previous).font(.caption).foregroundStyle(.secondary)
            Text(state.current).font(.subheadline.bold())
            Text(state.next).font(.caption).foregroundStyle(.secondary)
        }.lineLimit(1).minimumScaleFactor(0.75)
    }
}

struct CarLyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricActivity.self) { context in
            LyricLines(state: context.state).padding(8)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { LyricLines(state: context.state) }
            } compactLeading: {
                Image(systemName: "music.note")
            } compactTrailing: {
                Text(context.state.current).lineLimit(1)
            } minimal: {
                Image(systemName: "music.note")
            }
        }
        .supplementalActivityFamilies([.small])
    }
}

@main
struct CarLyricsWidgetBundle: WidgetBundle {
    var body: some Widget { CarLyricsLiveActivity() }
}
