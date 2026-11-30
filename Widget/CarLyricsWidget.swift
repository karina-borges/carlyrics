import ActivityKit
import SwiftUI
import WidgetKit

struct LyricLines: View {
    var state: LyricActivity.ContentState
    private func phrase(_ words: String, current: Bool = false) -> some View {
        Text(verbatim: words)
            .font(current ? .subheadline.bold() : .caption)
            .foregroundStyle(current ? .primary : .secondary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 2) {
                if !state.previous.isEmpty { phrase(state.previous) }
                phrase(state.current, current: true)
                if !state.next.isEmpty { phrase(state.next) }
            }
            VStack(alignment: .leading, spacing: 2) {
                phrase(state.current, current: true)
                if !state.next.isEmpty { phrase(state.next) }
            }
            phrase(state.current, current: true)
            Text(verbatim: state.current)
                .font(.caption.bold())
                .lineLimit(nil)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// WidgetKit renders the timed progress bar after the host app is suspended.
// The short fill interval reveals an already laid-out cue at its timestamp.
private struct TimedCues<Content: View>: View {
    let start: Date
    let interval: TimeInterval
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
                    let boundary = start.addingTimeInterval(Double(index) * interval)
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
    var dashboard = false
    var body: some View {
        if let start = state.scheduledStart {
            VStack(alignment: .leading, spacing: 1) {
                let end = start.addingTimeInterval(state.music?.duration ?? (Double(DemoLyrics.lines.count - 1) * DemoLyrics.interval))
                HStack {
                    if let music = state.music { Text(music.title).lineLimit(1) }
                    Text(timerInterval: start...end, countsDown: false).monospacedDigit()
                }.font(.caption2)
                if state.followsSampledCue == true {
                    LyricLines(state: state)
                } else {
                    TimedCues(start: start, interval: state.interval) { LyricLines(state: $0) }
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 8)
            .background(.black).foregroundStyle(.white)
        } else {
            VStack(alignment: .leading) {
                if let music = state.music {
                    if music.status == "Paused" {
                        Text("Paused · \(Int(music.position) / 60):\(String(format: "%02d", Int(music.position) % 60))").font(.caption2)
                    } else {
                        Text(music.title).font(.caption2).lineLimit(1)
                    }
                }
                LyricLines(state: state)
            }.padding(.horizontal, 8).padding(.vertical, dashboard ? 0 : 8)
        }
    }
}

private struct DashboardPanel<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        Color.black
            .overlay(alignment: .topLeading) {
                content()
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .foregroundStyle(.white)
            }
            .clipped()
    }
}

private struct ActivityCard: View {
    @Environment(\.activityFamily) private var family
    let state: LyricActivity.ContentState

    var body: some View {
        if family == .small {
            DashboardPanel { ActivityLines(state: state, dashboard: true) }
        } else {
            ActivityLines(state: state)
        }
    }
}

struct CarLyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricActivity.self) { context in
            ActivityCard(state: context.state)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { ActivityLines(state: context.state) }
            } compactLeading: {
                Image(systemName: "music.note")
            } compactTrailing: {
                if let start = context.state.scheduledStart, context.state.followsSampledCue != true {
                    TimedCues(start: start, interval: context.state.interval) { Text($0.current).lineLimit(1) }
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
