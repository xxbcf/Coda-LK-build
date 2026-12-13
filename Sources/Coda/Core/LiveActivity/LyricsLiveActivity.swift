import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

/// Keeps the Live Activity card alive while something is playing. The card is
/// deliberately plain — an icon and a label — and tapping it opens the app
/// through the coda:// scheme, which the system now-playing panel cannot do.
@available(iOS 16.2, *)
@MainActor
enum LyricsLiveActivity {
    /// The card always carries the same mark on its left side.
    private static let fixedIcon = "music.note"
    private static var current: Activity<CodaLyricsAttributes>?
    private static var lastPlaying: Bool?

    static func update(isPlaying: Bool) {
        guard SettingsManager.shared.lyricsLiveActivity else {
            end()
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let content = ActivityContent(
            state: CodaLyricsAttributes.ContentState(
                icon: Self.fixedIcon,
                text: SettingsManager.shared.liveActivityText,
                isPlaying: isPlaying
            ),
            staleDate: nil
        )

        if let activity = current {
            // The player ticks several times a second; the card only shows an
            // icon and a label, so a play/pause flip is the only real change.
            guard isPlaying != lastPlaying else { return }
            lastPlaying = isPlaying
            Task { await activity.update(content) }
            return
        }

        lastPlaying = isPlaying
        do {
            current = try Activity.request(
                attributes: CodaLyricsAttributes(appName: SettingsManager.shared.liveActivityText),
                content: content,
                pushType: nil
            )
        } catch {
            current = nil
        }
    }

    /// Re-pushes the card after the label setting changes.
    static func refresh(isPlaying: Bool) {
        guard SettingsManager.shared.lyricsLiveActivity else { return }
        let content = ActivityContent(
            state: CodaLyricsAttributes.ContentState(
                icon: Self.fixedIcon,
                text: SettingsManager.shared.liveActivityText,
                isPlaying: isPlaying
            ),
            staleDate: nil
        )
        lastPlaying = isPlaying
        if let activity = current {
            Task { await activity.update(content) }
        }
    }

    /// Ends the card. Called when playback is cleared or the setting is off.
    static func end() {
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