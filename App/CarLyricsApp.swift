import SwiftUI
import ActivityKit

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
            if let scheduledStart {
                TimelineView(.periodic(from: scheduledStart, by: DemoLyrics.interval)) { context in
                    VStack(spacing: 20) {
                        preview(DemoLyrics.state(at: DemoLyrics.index(at: context.date, since: scheduledStart)))
                    }
                }
            } else {
                preview(content)
            }
            Button(activity == nil ? "Start timed demo" : "Restart timed demo") {
                Task { await startTimedTest() }
            }.buttonStyle(.borderedProminent)
            Button("Next line") { Task { await advance() } }.disabled(activity == nil)
            Button("End demo") { Task { await stop() } }.disabled(activity == nil)
            Text(message).font(.footnote)
            Text("Test only while parked. No music integration yet.").font(.caption)
        }.padding().disabled(updating)
        .onAppear {
            activity = Activity<LyricActivity>.activities.first
            scheduledStart = activity?.content.state.scheduledStart
            if scheduledStart != nil {
                message = "A new line every 12 seconds. The final line stays visible at 0:48."
            }
            if let current = activity?.content.state.current {
                index = DemoLyrics.lines.firstIndex(of: current) ?? 0
            }
        }
        #if DEBUG
        .task {
            if CommandLine.arguments.contains("run-timed-demo") { await startTimedTest() }
        }
        #endif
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
        await activity?.end(nil, dismissalPolicy: .immediate)
        activity = nil
        scheduledStart = nil
        message = "Activity ended"
    }
}
