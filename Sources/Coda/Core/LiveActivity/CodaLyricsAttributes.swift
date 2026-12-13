import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

/// Shared shape of the lock-screen / Dynamic Island card.
/// Lives in CodaCore so both the app and the widget extension see one type.
public struct CodaLyricsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// SF Symbol shown on the left, e.g. "music.note".
        public var icon: String
        /// Text shown on the right; defaults to the app name.
        public var text: String
        public var isPlaying: Bool

        public init(icon: String, text: String, isPlaying: Bool) {
            self.icon = icon
            self.text = text
            self.isPlaying = isPlaying
        }
    }

    public var appName: String

    public init(appName: String) {
        self.appName = appName
    }
}
#endif