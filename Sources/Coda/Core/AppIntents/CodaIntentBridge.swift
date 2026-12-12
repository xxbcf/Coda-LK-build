import Foundation

/// The app shell's doorway into playback.
///
/// `PlayerService` lives inside CodaCore and is not public, but the Shortcuts
/// actions are declared by the app target (App Intents metadata is compiled
/// there), so the two meet here.
@MainActor
public enum CodaIntentBridge {
    public static var isPlaying: Bool {
        PlayerService.shared.isPlaying
    }

    public static var hasCurrentTrack: Bool {
        PlayerService.shared.hasCurrentTrack
    }

    public static func play() {
        guard PlayerService.shared.hasCurrentTrack else { return }
        if !PlayerService.shared.isPlaying { PlayerService.shared.togglePlayPause() }
    }

    public static func pause() {
        guard PlayerService.shared.hasCurrentTrack else { return }
        if PlayerService.shared.isPlaying { PlayerService.shared.togglePlayPause() }
    }

    public static func toggle() {
        guard PlayerService.shared.hasCurrentTrack else { return }
        PlayerService.shared.togglePlayPause()
    }
}