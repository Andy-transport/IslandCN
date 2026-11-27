# IslandCN

Native iOS app that shows Live Activities on the iPhone's real Dynamic Island,
inspired by the [islandcn](https://github.com/opencoredev/islandcn) React
component (MIT). This is a from-scratch SwiftUI + ActivityKit implementation,
not a webview wrapper.

## Activities

- **倒计时 (Countdown)** — preset durations, system-ticked remaining time and
  progress on the island and Lock Screen; shows 时间到 when finished.
- **秒表 (Stopwatch)** — counts up in real time; pause/resume supported.
- **正在播放 (Now Playing style)** — track title/artist, play/pause toggle,
  progress bar.

Each activity renders in Dynamic Island compact, expanded and minimal
presentations plus the Lock Screen.

## Build

`build.sh` compiles the app and the WidgetKit extension with `swiftc`
(no Xcode project, no signing) and zips an unsigned IPA. GitHub Actions
(`.github/workflows/build-ipa.yml`, runner `xcode-27`) runs it and publishes
the IPA as a release asset.

- Bundle ID: `com.andytransport.islandcn`
- Widget extension: `com.andytransport.islandcn.widget`
- Deployment target: iOS 17.0 (Live Activities need iOS 16.1+)
- Built with Xcode 27.2 / SDK 27.2

Note: the IPA contains an app extension (required for Live Activities);
signing tools that cannot sign appex will refuse it.
