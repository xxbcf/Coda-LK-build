import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

/// Shared shape of the lock-screen / Dynamic Island lyrics card.
/// Lives in CodaCore so both the app and the widget extension see one type.
public struct CodaLyricsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// The lyric line to show. Empty means "no lyric yet" — the view falls
        /// back to the song title.
        public var line: String
        public var title: String
        public var artist: String
        public var isPlaying: Bool

        public init(line: String, title: String, artist: String, isPlaying: Bool) {
            self.line = line
            self.title = title
            self.artist = artist
            self.isPlaying = isPlaying
        }
    }

    public var appName: String

    public init(appName: String) {
        self.appName = appName
    }
}
#endif