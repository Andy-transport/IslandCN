import ActivityKit
import Foundation

// Shared Live Activity attributes for IslandCN.
// This file is compiled into BOTH the app (to start/update activities)
// and the widget extension (to render them). ActivityKit matches an
// activity to its widget configuration by the attributes type name,
// so the type names here must stay identical in both targets.

// MARK: - Countdown timer

struct CountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// When the countdown reaches zero.
        var endDate: Date
        /// Total length of the countdown in seconds (for the progress bar).
        var totalSeconds: Double
    }
    /// Fixed at start, e.g. "倒计时".
    var title: String
}

// MARK: - Stopwatch

struct StopwatchAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Start of the current running segment. When resumed after a
        /// pause this is shifted backwards by `pausedElapsed`, so
        /// `Date.now - startDate` is always the true elapsed time.
        var startDate: Date
        var isPaused: Bool
        /// Elapsed seconds frozen at the moment of pausing.
        var pausedElapsed: Double
    }
    var title: String
}

// MARK: - Now playing (style)

struct NowPlayingAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var isPlaying: Bool
        /// Start of the current playing segment, shifted backwards by
        /// `pausedElapsed` on resume (same trick as the stopwatch).
        var segmentStart: Date
        var pausedElapsed: Double
        /// Track length in seconds (for the progress bar).
        var duration: Double
    }
    var trackTitle: String
    var artist: String
}
