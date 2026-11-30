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

// WidgetKit renders the timed progress bar after the host app is suspended.
// The short fill interval reveals an already laid-out cue at its timestamp.
private struct TimedCues<Content: View>: View {
    let start: Date
    @ViewBuilder var content: (LyricActivity.ContentState) -> Content

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(DemoLyrics.lines.indices, id: \.self) { index in
                let cue = content(DemoLyrics.state(at: index))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .foregroundStyle(.white).background(.black)
                if index == 0 {
                    cue
                } else {
                    let boundary = start.addingTimeInterval(Double(index) * DemoLyrics.interval)
                    let reveal = ProgressView(timerInterval: boundary...boundary.addingTimeInterval(0.15),
                                              countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                        .progressViewStyle(.linear).tint(.white)
                        .scaleEffect(x: 1, y: 100)
                        .background(.black).compositingGroup().contrast(8).luminanceToAlpha()
                    // Reapplying the mask suppresses the translucent unfilled track on CarPlay.
                    cue.mask(reveal).mask(reveal).mask(reveal)

                }
            }
        }
        .clipped()
    }
}

private struct ActivityLines: View {
    let state: LyricActivity.ContentState
    var body: some View {
        if let start = state.scheduledStart {
            VStack(alignment: .leading, spacing: 1) {
                let end = start.addingTimeInterval(Double(DemoLyrics.lines.count - 1) * DemoLyrics.interval)
                Text(timerInterval: start...end, countsDown: false)
                    .monospacedDigit().font(.caption2)
                TimedCues(start: start) { LyricLines(state: $0) }
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 8)
            .background(.black).foregroundStyle(.white)
        } else {
            LyricLines(state: state).padding(8)
        }
    }
}

struct CarLyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricActivity.self) { context in
            ActivityLines(state: context.state)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { ActivityLines(state: context.state) }
            } compactLeading: {
                Image(systemName: "music.note")
            } compactTrailing: {
                if let start = context.state.scheduledStart {
                    TimedCues(start: start) { Text($0.current).lineLimit(1) }
                } else {
                    Text(context.state.current).lineLimit(1)
                }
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
