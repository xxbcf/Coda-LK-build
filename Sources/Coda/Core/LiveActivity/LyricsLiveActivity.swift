import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

/// Keeps a Live Activity in step with playback: the current lyric line on the
/// lock screen and in the Dynamic Island. Tapping the card opens the app
/// (URL scheme `coda://`), which the system's own now-playing card cannot do.
@available(iOS 16.2, *)
@MainActor
enum LyricsLiveActivity {
    private static var current: Activity<CodaLyricsAttributes>?
    private static var lastLine: String = ""
    private static var lastPlaying: Bool?

    static func update(line: String, title: String, artist: String, isPlaying: Bool) {
        guard SettingsManager.shared.lyricsLiveActivity else {
            end()
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return
        }
        let content = ActivityContent(
            state: CodaLyricsAttributes.ContentState(
                line: line, title: title, artist: artist, isPlaying: isPlaying),
            staleDate: nil
        )

        if let activity = current {
            // Only push when something visible changed: a lyric change or a
            // play/pause flip. The player ticks several times a second.
            guard line != lastLine || isPlaying != lastPlaying else { return }
            lastLine = line
            lastPlaying = isPlaying
            Task { await activity.update(content) }
            return
        }

        lastLine = line
        lastPlaying = isPlaying
        do {
            current = try Activity.request(
                attributes: CodaLyricsAttributes(appName: "Coda"),
                content: content,
                pushType: nil
            )
        } catch {
            current = nil
        }
    }

    /// Ends the card. Called when playback stops, the song is cleared, or the
    /// setting is switched off.
    static func end() {
        lastLine = ""
        lastPlaying = nil
        if let activity = current {
            current = nil
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
            return
        }
        for activity in Activity<CodaLyricsAttributes>.activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
#endif