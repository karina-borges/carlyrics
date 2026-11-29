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
    private let lines = ["The morning paints the sky", "A quiet road unfolds", "The sunlight finds the sea", "A new horizon glows", "We watch the clouds drift by"]
    private var content: LyricActivity.ContentState {
        .init(previous: lines[(index + lines.count - 1) % lines.count], current: lines[index], next: lines[(index + 1) % lines.count])
    }
    var body: some View {
        VStack(spacing: 20) {
            Text("CarLyrics POC").font(.largeTitle.bold())
            Text(content.previous).foregroundStyle(.secondary)
            Text(content.current).font(.title2.bold())
            Text(content.next).foregroundStyle(.secondary)
            Button("Start demo") { Task { await start() } }.disabled(activity != nil)
            Button("Next line") { Task { await advance() } }.disabled(activity == nil)
            Toggle("Auto advance (foreground)", isOn: $running).disabled(activity == nil)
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
        .onAppear { activity = Activity<LyricActivity>.activities.first }
    }
    @MainActor private func start() async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { message = "Enable Live Activities in Settings"; return }
        do {
            activity = try Activity.request(attributes: LyricActivity(title: "Demo"), content: .init(state: content, staleDate: nil), pushType: nil)
            message = "Activity started"
        } catch { message = error.localizedDescription }
    }
    @MainActor private func advance() async {
        guard let activity else { return }
        index = (index + 1) % lines.count
        await activity.update(.init(state: content, staleDate: nil))
        message = "Updated line \(index + 1)"
    }
    @MainActor private func stop() async {
        running = false
        await activity?.end(nil, dismissalPolicy: .immediate)
        activity = nil
        message = "Activity ended"
    }
}
