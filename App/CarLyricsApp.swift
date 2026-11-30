import SwiftUI
import ActivityKit

@main
struct CarLyricsApp: App {
    var body: some Scene { WindowGroup { DemoView() } }
}

struct DemoView: View {
    @State private var activity: Activity<LyricActivity>?
    @State private var index = 0
    @State private var running = false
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
            Button("Start timed test") { Task { await startTimedTest() } }
            Button("Start demo") { Task { await start() } }.disabled(activity != nil)
            Button("Next line") { Task { await advance() } }.disabled(activity == nil || scheduledStart != nil)
            Toggle("Auto advance (foreground)", isOn: $running).disabled(activity == nil || scheduledStart != nil)
            Button("End demo") { Task { await stop() } }.disabled(activity == nil)
            Text(message).font(.footnote)
            Text("Test only while parked. No music integration yet.").font(.caption)
        }.padding()
        .task(id: running) {
            guard running else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                guard !Task.isCancelled else { return }
                await advance()
            }
        }
        .onAppear {
            activity = Activity<LyricActivity>.activities.first
            scheduledStart = activity?.content.state.scheduledStart
            if let current = activity?.content.state.current {
                index = DemoLyrics.lines.firstIndex(of: current) ?? 0
            }
        }
    }
    @MainActor private func start() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { message = "Enable Live Activities in Settings"; return }
        do {
            activity = try Activity.request(attributes: LyricActivity(title: "Demo"), content: .init(state: content, staleDate: nil), pushType: nil)
            message = "Activity started"
        } catch { message = error.localizedDescription }
    }
    @MainActor private func startTimedTest() async {
        running = false
        let startDate = Date.now
        var first = DemoLyrics.state(at: 0)
        first.scheduledStart = startDate
        let firstCue = ActivityContent(state: first, staleDate: nil)
        do {
            if let activity {
                await activity.update(firstCue)
            } else {
                activity = try Activity.request(attributes: LyricActivity(title: "Demo"), content: firstCue, pushType: nil)
            }
            scheduledStart = startDate
            index = 0
            message = "Five lines, four seconds each. The last line stays visible."
        } catch { message = error.localizedDescription }
    }
    @MainActor private func advance() async {
        guard let activity, scheduledStart == nil else { return }
        index = (index + 1) % DemoLyrics.lines.count
        await activity.update(.init(state: content, staleDate: nil))
        message = "Updated line \(index + 1)"
    }
    @MainActor private func stop() async {
        running = false
        await activity?.end(nil, dismissalPolicy: .immediate)
        activity = nil
        scheduledStart = nil
        message = "Activity ended"
    }
}
