import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var manager: ActivityManager
    @State private var countdownMinutes = 5
    @State private var trackTitle = "Midnight City"
    @State private var artist = "IslandCN"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if !manager.activitiesEnabled {
                        disabledHint
                    }
                    countdownCard
                    stopwatchCard
                    nowPlayingCard
                    if let message = manager.errorMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Text("活动会显示在灵动岛和锁定屏幕上，计时由系统实时刷新。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
            }
            .background(Color.black)
            .navigationTitle("IslandCN")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { manager.refreshAuthorization() }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 4) {
            Image(systemName: "capsule.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white)
            Text("灵动岛实时活动")
                .font(.title3).fontWeight(.semibold)
            Text("点下面的开始，活动就会出现在灵动岛上")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var disabledHint: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text("实时活动已关闭：请到「设置 > IslandCN > 实时活动」里打开，然后回来点开始。")
                .font(.footnote)
        }
        .padding(12)
        .background(Color.orange.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Countdown

    private var countdownCard: some View {
        card(title: "倒计时", systemImage: "timer", tint: .orange) {
            Picker("时长", selection: $countdownMinutes) {
                Text("1 分钟").tag(1)
                Text("5 分钟").tag(5)
                Text("10 分钟").tag(10)
                Text("25 分钟").tag(25)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 12) {
                Button {
                    manager.startCountdown(minutes: countdownMinutes)
                } label: {
                    Label("开始", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                Button(role: .destructive) {
                    manager.endCountdown()
                } label: {
                    Label("结束", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!manager.countdownRunning)
            }
            statusText(running: manager.countdownRunning, runningText: "倒计时进行中，去看灵动岛")
        }
    }

    // MARK: - Stopwatch

    private var stopwatchCard: some View {
        card(title: "秒表", systemImage: "stopwatch", tint: .green) {
            HStack(spacing: 12) {
                if !manager.stopwatchRunning {
                    Button {
                        manager.startStopwatch()
                    } label: {
                        Label("开始", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                } else if manager.stopwatchPaused {
                    Button {
                        manager.resumeStopwatch()
                    } label: {
                        Label("继续", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                } else {
                    Button {
                        manager.pauseStopwatch()
                    } label: {
                        Label("暂停", systemImage: "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                Button(role: .destructive) {
                    manager.endStopwatch()
                } label: {
                    Label("结束", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!manager.stopwatchRunning)
            }
            statusText(
                running: manager.stopwatchRunning,
                runningText: manager.stopwatchPaused ? "秒表已暂停" : "秒表计时中，去看灵动岛")
        }
    }

    // MARK: - Now playing

    private var nowPlayingCard: some View {
        card(title: "正在播放", systemImage: "music.note", tint: .pink) {
            TextField("歌名", text: $trackTitle)
                .textFieldStyle(.roundedBorder)
            TextField("歌手", text: $artist)
                .textFieldStyle(.roundedBorder)
            HStack(spacing: 12) {
                if !manager.nowPlayingRunning {
                    Button {
                        manager.startNowPlaying(trackTitle: trackTitle, artist: artist)
                    } label: {
                        Label("开始", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pink)
                } else {
                    Button {
                        manager.toggleNowPlaying()
                    } label: {
                        Label(
                            manager.nowPlayingIsPlaying ? "暂停" : "播放",
                            systemImage: manager.nowPlayingIsPlaying ? "pause.fill" : "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.pink)
                }
                Button(role: .destructive) {
                    manager.endNowPlaying()
                } label: {
                    Label("结束", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!manager.nowPlayingRunning)
            }
            statusText(
                running: manager.nowPlayingRunning,
                runningText: manager.nowPlayingIsPlaying ? "播放中，去看灵动岛" : "已暂停")
        }
    }

    // MARK: - Helpers

    private func card<Content: View>(
        title: String,
        systemImage: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .foregroundStyle(tint)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(white: 0.12))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func statusText(running: Bool, runningText: String) -> some View {
        Text(running ? runningText : "未开始")
            .font(.footnote)
            .foregroundStyle(running ? Color.green : Color.secondary)
    }
}
