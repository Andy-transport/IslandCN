import ActivityKit
import Foundation

/// Owns the three Live Activities and mirrors their state for the UI.
/// Every ActivityKit call is guarded: if Live Activities are disabled
/// in Settings, or a request throws, we surface a hint instead of
/// crashing.
@MainActor
final class ActivityManager: ObservableObject {
    @Published var activitiesEnabled: Bool = ActivityAuthorizationInfo().areActivitiesEnabled
    @Published var errorMessage: String?

    @Published var countdownRunning = false
    @Published var stopwatchRunning = false
    @Published var stopwatchPaused = false
    @Published var nowPlayingRunning = false
    @Published var nowPlayingIsPlaying = false

    private var countdown: Activity<CountdownAttributes>?
    private var stopwatch: Activity<StopwatchAttributes>?
    private var nowPlaying: Activity<NowPlayingAttributes>?

    /// Track length used by the now-playing activity (3:30).
    static let trackDuration: Double = 210

    init() {
        reattach()
    }

    // MARK: - Authorization

    func refreshAuthorization() {
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
    }

    private func requireEnabled() -> Bool {
        refreshAuthorization()
        if !activitiesEnabled {
            errorMessage = "实时活动已关闭：请到「设置 > IslandCN > 实时活动」里打开。"
            return false
        }
        return true
    }

    // MARK: - Countdown

    func startCountdown(minutes: Int) {
        guard requireEnabled() else { return }
        Task {
            await endCountdownInternal()
            let total = Double(minutes * 60)
            let endDate = Date.now.addingTimeInterval(total)
            let state = CountdownAttributes.ContentState(endDate: endDate, totalSeconds: total)
            let content = ActivityContent(state: state, staleDate: endDate)
            do {
                let activity = try Activity.request(
                    attributes: CountdownAttributes(title: "倒计时"),
                    content: content,
                    pushType: nil
                )
                countdown = activity
                countdownRunning = true
                errorMessage = nil
                observeCountdown(activity)
            } catch {
                errorMessage = "倒计时启动失败：\(error.localizedDescription)"
            }
        }
    }

    func endCountdown() {
        Task { await endCountdownInternal() }
    }

    private func endCountdownInternal() async {
        if let activity = countdown {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        countdown = nil
        countdownRunning = false
    }

    // MARK: - Stopwatch

    func startStopwatch() {
        guard requireEnabled() else { return }
        Task {
            await endStopwatchInternal()
            let state = StopwatchAttributes.ContentState(
                startDate: .now, isPaused: false, pausedElapsed: 0)
            let content = ActivityContent(state: state, staleDate: nil)
            do {
                let activity = try Activity.request(
                    attributes: StopwatchAttributes(title: "秒表"),
                    content: content,
                    pushType: nil
                )
                stopwatch = activity
                stopwatchRunning = true
                stopwatchPaused = false
                errorMessage = nil
                observeStopwatch(activity)
            } catch {
                errorMessage = "秒表启动失败：\(error.localizedDescription)"
            }
        }
    }

    func pauseStopwatch() {
        guard let activity = stopwatch else { return }
        let elapsed = Date.now.timeIntervalSince(activity.content.state.startDate)
        let state = StopwatchAttributes.ContentState(
            startDate: activity.content.state.startDate,
            isPaused: true,
            pausedElapsed: elapsed)
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
        stopwatchPaused = true
    }

    func resumeStopwatch() {
        guard let activity = stopwatch else { return }
        let elapsed = activity.content.state.pausedElapsed
        let state = StopwatchAttributes.ContentState(
            startDate: Date.now.addingTimeInterval(-elapsed),
            isPaused: false,
            pausedElapsed: elapsed)
        Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
        stopwatchPaused = false
    }

    func endStopwatch() {
        Task { await endStopwatchInternal() }
    }

    private func endStopwatchInternal() async {
        if let activity = stopwatch {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        stopwatch = nil
        stopwatchRunning = false
        stopwatchPaused = false
    }

    // MARK: - Now playing

    func startNowPlaying(trackTitle: String, artist: String) {
        guard requireEnabled() else { return }
        Task {
            await endNowPlayingInternal()
            let state = NowPlayingAttributes.ContentState(
                isPlaying: true,
                segmentStart: .now,
                pausedElapsed: 0,
                duration: Self.trackDuration)
            let content = ActivityContent(state: state, staleDate: nil)
            do {
                let activity = try Activity.request(
                    attributes: NowPlayingAttributes(
                        trackTitle: trackTitle.isEmpty ? "未命名歌曲" : trackTitle,
                        artist: artist.isEmpty ? "未知艺人" : artist),
                    content: content,
                    pushType: nil
                )
                nowPlaying = activity
                nowPlayingRunning = true
                nowPlayingIsPlaying = true
                errorMessage = nil
                observeNowPlaying(activity)
            } catch {
                errorMessage = "正在播放启动失败：\(error.localizedDescription)"
            }
        }
    }

    func toggleNowPlaying() {
        guard let activity = nowPlaying else { return }
        let current = activity.content.state
        let newState: NowPlayingAttributes.ContentState
        if current.isPlaying {
            let elapsed = Date.now.timeIntervalSince(current.segmentStart)
            newState = NowPlayingAttributes.ContentState(
                isPlaying: false,
                segmentStart: current.segmentStart,
                pausedElapsed: elapsed,
                duration: current.duration)
            nowPlayingIsPlaying = false
        } else {
            newState = NowPlayingAttributes.ContentState(
                isPlaying: true,
                segmentStart: Date.now.addingTimeInterval(-current.pausedElapsed),
                pausedElapsed: current.pausedElapsed,
                duration: current.duration)
            nowPlayingIsPlaying = true
        }
        Task { await activity.update(ActivityContent(state: newState, staleDate: nil)) }
    }

    func endNowPlaying() {
        Task { await endNowPlayingInternal() }
    }

    private func endNowPlayingInternal() async {
        if let activity = nowPlaying {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        nowPlaying = nil
        nowPlayingRunning = false
        nowPlayingIsPlaying = false
    }

    // MARK: - Reattach & observe

    /// After a relaunch, pick up activities that are still running so
    /// the UI reflects reality and End buttons keep working.
    private func reattach() {
        if let activity = Activity<CountdownAttributes>.activities.first {
            countdown = activity
            countdownRunning = activity.activityState == .active
            observeCountdown(activity)
        }
        if let activity = Activity<StopwatchAttributes>.activities.first {
            stopwatch = activity
            stopwatchRunning = activity.activityState == .active
            stopwatchPaused = activity.content.state.isPaused
            observeStopwatch(activity)
        }
        if let activity = Activity<NowPlayingAttributes>.activities.first {
            nowPlaying = activity
            nowPlayingRunning = activity.activityState == .active
            nowPlayingIsPlaying = activity.content.state.isPlaying
            observeNowPlaying(activity)
        }
    }

    private func observeCountdown(_ activity: Activity<CountdownAttributes>) {
        Task {
            for await state in activity.activityStateUpdates {
                if state == .ended || state == .dismissed {
                    countdownRunning = false
                    if countdown?.id == activity.id { countdown = nil }
                }
            }
        }
    }

    private func observeStopwatch(_ activity: Activity<StopwatchAttributes>) {
        Task {
            for await state in activity.activityStateUpdates {
                if state == .ended || state == .dismissed {
                    stopwatchRunning = false
                    stopwatchPaused = false
                    if stopwatch?.id == activity.id { stopwatch = nil }
                }
            }
        }
    }

    private func observeNowPlaying(_ activity: Activity<NowPlayingAttributes>) {
        Task {
            for await state in activity.activityStateUpdates {
                if state == .ended || state == .dismissed {
                    nowPlayingRunning = false
                    nowPlayingIsPlaying = false
                    if nowPlaying?.id == activity.id { nowPlaying = nil }
                }
            }
        }
    }
}
