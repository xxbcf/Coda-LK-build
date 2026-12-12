import Combine
import Foundation
import MediaPlayer

/// System Now Playing integration: media keys, Control Center, lock-screen metadata.
@MainActor
final class NowPlayingManager {
    static let shared = NowPlayingManager()

    private weak var player: PlayerService?
    private var artworkTask: Task<Void, Never>?
    private var playbackStateCancellables: Set<AnyCancellable> = []
    private var info: [String: Any] = [:]

    /// The real title/artist of the current track. The lock-screen lyric line
    /// overwrites the title in `info`, so the originals live here to restore.
    private var baseTitle: String = ""
    private var baseArtist: String = ""
    /// The lyric line currently written into `info`, to skip needless pushes.
    private var currentLyricLine: String?

    private init() {}

    func attach(to player: PlayerService) {
        self.player = player
        playbackStateCancellables.removeAll()
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak player] _ in
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            if !player.isPlaying { player.togglePlayPause() }
            return .success
        }
        center.pauseCommand.addTarget { [weak player] _ in
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            if player.isPlaying { player.togglePlayPause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak player] _ in
            guard let player, player.hasCurrentTrack else { return .noActionableNowPlayingItem }
            player.togglePlayPause()
            return .success
        }
        center.nextTrackCommand.addTarget { [weak player] _ in
            player?.next()
            return .success
        }
        center.previousTrackCommand.addTarget { [weak player] _ in
            player?.previous()
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak player] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            player?.seek(to: event.positionTime)
            return .success
        }

        // Like feedback (Control Center long-press / CarPlay; isActive = hearted)
        center.likeCommand.isEnabled = true
        center.likeCommand.localizedTitle = String(localized: "喜欢")
        center.likeCommand.localizedShortTitle = String(localized: "喜欢")
        center.likeCommand.addTarget { [weak player] _ in
            guard let track = player?.currentTrack else { return .noActionableNowPlayingItem }
            Task { @MainActor in
                await AccountStore.shared.toggleLike(trackID: track.id)
                NowPlayingManager.shared.refreshLikeState()
            }
            return .success
        }

        // NB: we deliberately do NOT register skipForward/skipBackward (±15s).
        // Enabling those commands makes iOS show "back 15s / forward 15s" on the
        // lock screen and Dynamic Island *instead of* previous/next track — a
        // podcast-style layout that's wrong for a music player and hid the
        // skip-track buttons (#83, #87). Previous/next above stay the system
        // media buttons everywhere, including CarPlay.

        // Shuffle / Repeat — backs the shuffle and repeat buttons on the CarPlay Now Playing screen.
        center.changeShuffleModeCommand.addTarget { [weak player] event in
            guard let player,
                  let event = event as? MPChangeShuffleModeCommandEvent else { return .commandFailed }
            let wantOn = event.shuffleType != .off
            if player.shuffleEnabled != wantOn { player.toggleShuffle() }
            return .success
        }
        center.changeRepeatModeCommand.addTarget { [weak player] event in
            guard let player,
                  let event = event as? MPChangeRepeatModeCommandEvent else { return .commandFailed }
            // MPRepeatType: .off / .one / .all → RepeatMode: .off / .one / .all
            let target: RepeatMode? = switch event.repeatType {
                case .off:  .off
                case .one:  .one
                case .all:  .all
                default:    nil
            }
            if let target, player.repeatMode != target { player.repeatMode = target }
            return .success
        }

        #if os(macOS)
        // Shuffle is one of the queue orders on macOS (`shuffleEnabled` is
        // derived), so observe the order and map it back to on/off.
        player.$queueOrder
            .map { $0 == .shuffled }
            .removeDuplicates()
            .sink { enabled in
                center.changeShuffleModeCommand.currentShuffleType = enabled ? .items : .off
            }
            .store(in: &playbackStateCancellables)
        #else
        player.$shuffleEnabled
            .removeDuplicates()
            .sink { enabled in
                center.changeShuffleModeCommand.currentShuffleType = enabled ? .items : .off
            }
            .store(in: &playbackStateCancellables)
        #endif

        player.$repeatMode
            .removeDuplicates()
            .sink { mode in
                center.changeRepeatModeCommand.currentRepeatType = switch mode {
                case .off: .off
                case .one: .one
                case .all: .all
                }
            }
            .store(in: &playbackStateCancellables)
    }

    /// Reflects the current track's hearted state on the like command.
    func refreshLikeState() {
        guard let track = player?.currentTrack else {
            MPRemoteCommandCenter.shared().likeCommand.isActive = false
            return
        }
        MPRemoteCommandCenter.shared().likeCommand.isActive =
            AccountStore.shared.isLiked(track.id)
    }

    func updateMetadata(for track: Track, duration: TimeInterval) {
        info = [
            MPMediaItemPropertyTitle: track.name,
            MPMediaItemPropertyArtist: track.artistNames,
            MPMediaItemPropertyAlbumTitle: track.album.name,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            // Declare the session as audio so system surfaces treat it as a
            // complete now-playing app (best-effort hardening for #36/#40).
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        baseTitle = track.name
        baseArtist = track.artistNames
        currentLyricLine = nil
        applyLockScreenLyric(at: 0)
        updateLyricsLiveActivity(at: 0)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        refreshLikeState()

        artworkTask?.cancel()
        // 1024px: the lock screen's tap-to-fullscreen artwork presentation
        // needs high-resolution art to engage.
        guard let url = track.album.picUrl?.resizedImageURL(1024) else { return }
        artworkTask = Task { [weak self] in
            let apply: ImageCache.CachedImageHandler = { [weak self] image in
                guard let self, !Task.isCancelled else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                self.info[MPMediaItemPropertyArtwork] = artwork
                MPNowPlayingInfoCenter.default().nowPlayingInfo = self.info
            }
            if let image = await ImageCache.shared.image(for: url, onCachedImage: apply) {
                apply(image)
            }
        }
    }

    func updateElapsed(_ elapsed: TimeInterval, rate: Double) {
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        applyLockScreenLyric(at: elapsed)
        updateLyricsLiveActivity(at: elapsed)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = rate > 0 ? .playing : .paused
    }

    /// The lyric line that belongs to `elapsed`, or nil when there is none.
    private func lyricText(at elapsed: TimeInterval) -> String? {
        guard let player, !baseTitle.isEmpty else { return nil }
        guard let lyrics = player.lyrics, !lyrics.isEmpty else { return nil }
        let time = elapsed + player.lyricsTimeOffset
        guard let index = lyrics.activeIndex(at: time) else { return nil }
        let lines = lyrics.synchronizedLines
        guard index < lines.count else { return nil }
        let text = lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// Pushes the current line to the Live Activity card, whose tap opens the app.
    private func updateLyricsLiveActivity(at elapsed: TimeInterval) {
        #if os(iOS)
        if #available(iOS 16.2, *) {
            LyricsLiveActivity.update(
                line: lyricText(at: elapsed) ?? "",
                title: baseTitle,
                artist: baseArtist,
                isPlaying: player?.isPlaying ?? false
            )
        }
        #endif
    }

    /// iOS has no public scrolling-lyric surface, so the current line is written
    /// into the now-playing title, and the second line carries "title - artist"
    /// so the song stays identifiable while the lyric is showing.
    private func applyLockScreenLyric(at elapsed: TimeInterval) {
        guard SettingsManager.shared.lockScreenLyrics else {
            if currentLyricLine != nil {
                info[MPMediaItemPropertyTitle] = baseTitle
                info[MPMediaItemPropertyArtist] = baseArtist
                currentLyricLine = nil
            }
            return
        }
        guard let player, !baseTitle.isEmpty else { return }
        guard let lyrics = player.lyrics, !lyrics.isEmpty else { return }
        let time = elapsed + player.lyricsTimeOffset
        guard let index = lyrics.activeIndex(at: time) else { return }
        let lines = lyrics.synchronizedLines
        guard index < lines.count else { return }
        let text = lines[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text != currentLyricLine else { return }
        currentLyricLine = text
        info[MPMediaItemPropertyTitle] = text
        info[MPMediaItemPropertyArtist] = "\(baseTitle) - \(baseArtist)"
    }

    /// Puts the plain title/artist back, e.g. when the lyric setting is turned off.
    func clearLockScreenLyric() {
        currentLyricLine = nil
        guard !baseTitle.isEmpty else { return }
        info[MPMediaItemPropertyTitle] = baseTitle
        info[MPMediaItemPropertyArtist] = baseArtist
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func clear() {
        artworkTask?.cancel()
        artworkTask = nil
        info = [:]
        baseTitle = ""
        baseArtist = ""
        currentLyricLine = nil
        #if os(iOS)
        if #available(iOS 16.2, *) {
            LyricsLiveActivity.end()
        }
        #endif
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        MPRemoteCommandCenter.shared().likeCommand.isActive = false
    }
}
