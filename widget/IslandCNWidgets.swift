import SwiftUI
import WidgetKit
import ActivityKit
import Foundation

@main
struct IslandCNWidgets: WidgetBundle {
    var body: some Widget {
        CountdownActivityWidget()
        StopwatchActivityWidget()
        NowPlayingActivityWidget()
    }
}

// MARK: - Countdown

struct CountdownActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownAttributes.self) { context in
            CountdownLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.title, systemImage: "timer")
                        .font(.headline)
                        .foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountdownTimeText(context: context)
                        .font(.title3).fontWeight(.semibold)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    CountdownProgress(context: context)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(.orange)
            } compactTrailing: {
                CountdownTimeText(context: context)
                    .font(.caption2)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct CountdownLockScreenView: View {
    let context: ActivityViewContext<CountdownAttributes>
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(context.attributes.title, systemImage: "timer")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Spacer()
                CountdownTimeText(context: context)
                    .font(.title2).fontWeight(.bold)
            }
            CountdownProgress(context: context)
        }
        .padding(14)
    }
}

/// Remaining time, ticked by the system. Shows "时间到" once the
/// activity goes stale (staleDate == endDate).
struct CountdownTimeText: View {
    let context: ActivityViewContext<CountdownAttributes>
    var body: some View {
        if context.isStale {
            Text("时间到")
                .foregroundStyle(.orange)
        } else {
            // Clamp the start so the range stays valid in the instant
            // between endDate passing and the stale re-render.
            Text(timerInterval: min(Date.now, context.state.endDate)...context.state.endDate, countsDown: true)
                .monospacedDigit()
        }
    }
}

struct CountdownProgress: View {
    let context: ActivityViewContext<CountdownAttributes>
    var body: some View {
        let end = context.state.endDate
        let start = end.addingTimeInterval(-context.state.totalSeconds)
        ProgressView(timerInterval: start...end, countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .tint(.orange)
    }
}

// MARK: - Stopwatch

struct StopwatchActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StopwatchAttributes.self) { context in
            StopwatchLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.title, systemImage: "stopwatch")
                        .font(.headline)
                        .foregroundStyle(.green)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StopwatchTimeText(context: context)
                        .font(.title3).fontWeight(.semibold)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.isPaused ? "已暂停" : "计时中")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "stopwatch")
                    .foregroundStyle(.green)
            } compactTrailing: {
                StopwatchTimeText(context: context)
                    .font(.caption2)
            } minimal: {
                Image(systemName: "stopwatch")
                    .foregroundStyle(.green)
            }
        }
    }
}

struct StopwatchLockScreenView: View {
    let context: ActivityViewContext<StopwatchAttributes>
    var body: some View {
        HStack {
            Label(context.attributes.title, systemImage: "stopwatch")
                .font(.headline)
                .foregroundStyle(.green)
            Spacer()
            StopwatchTimeText(context: context)
                .font(.title2).fontWeight(.bold)
            if context.state.isPaused {
                Text("已暂停")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
    }
}

/// Elapsed time: system-ticked while running, frozen while paused.
struct StopwatchTimeText: View {
    let context: ActivityViewContext<StopwatchAttributes>
    var body: some View {
        if context.state.isPaused {
            Text(formatElapsed(context.state.pausedElapsed))
                .monospacedDigit()
        } else {
            Text(timerInterval: context.state.startDate...Date.distantFuture, countsDown: false)
                .monospacedDigit()
        }
    }
}

// MARK: - Now playing

struct NowPlayingActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NowPlayingAttributes.self) { context in
            NowPlayingLockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        ArtworkView(size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.attributes.trackTitle)
                                .font(.headline)
                                .lineLimit(1)
                            Text(context.attributes.artist)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(.pink)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    NowPlayingProgress(context: context)
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "music.note")
                    .foregroundStyle(.pink)
            } compactTrailing: {
                Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
                    .foregroundStyle(.pink)
            } minimal: {
                Image(systemName: "music.note")
                    .foregroundStyle(.pink)
            }
        }
    }
}

struct NowPlayingLockScreenView: View {
    let context: ActivityViewContext<NowPlayingAttributes>
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ArtworkView(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.trackTitle)
                        .font(.headline)
                        .lineLimit(1)
                    Text(context.attributes.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2)
                    .foregroundStyle(.pink)
            }
            NowPlayingProgress(context: context)
        }
        .padding(14)
    }
}

struct NowPlayingProgress: View {
    let context: ActivityViewContext<NowPlayingAttributes>
    var body: some View {
        let state = context.state
        if state.isPlaying {
            let end = state.segmentStart.addingTimeInterval(state.duration)
            ProgressView(timerInterval: state.segmentStart...end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(.pink)
        } else {
            ProgressView(value: min(state.pausedElapsed, state.duration), total: state.duration)
                .tint(.pink)
        }
    }
}

struct ArtworkView: View {
    let size: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22)
            .fill(LinearGradient(
                colors: [.pink, .purple],
                startPoint: .topLeading,
                endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: "music.note")
                    .foregroundStyle(.white)
                    .font(.system(size: size * 0.42))
            }
    }
}

// MARK: - Helpers

func formatElapsed(_ seconds: Double) -> String {
    let total = max(0, Int(seconds))
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    if h > 0 {
        return String(format: "%d:%02d:%02d", h, m, s)
    }
    return String(format: "%02d:%02d", m, s)
}
