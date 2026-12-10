import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// Plays one live stream at a time and keeps the system "Now Playing" info
/// (lock screen, Control Center, CarPlay) in sync.
@MainActor
@Observable
final class RadioPlayer {
    static let shared = RadioPlayer()

    enum State: Equatable {
        case idle
        case buffering
        case playing
        case paused
        case failed

        var label: String {
            switch self {
            case .idle: "Ready"
            case .buffering: "Buffering…"
            case .playing: "Live stream active"
            case .paused: "Playback paused"
            case .failed: "Stream error"
            }
        }
    }

    private(set) var current: Station?
    private(set) var state: State = .idle
    /// Song title sent by the stream (ICY / HLS timed metadata), when there is one.
    private(set) var trackTitle: String?

    var isPlaying: Bool { state == .playing || state == .buffering }

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var playerObservation: NSKeyValueObservation?
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?
    @ObservationIgnored private var metadataReader: MetadataReader?
    @ObservationIgnored private var resumeAfterInterruption = false

    private init() {
        player.automaticallyWaitsToMinimizeStalling = true
        configureRemoteCommands()
        observePlayer()
        observeAudioSession()
    }

    // MARK: - Controls

    func play(_ station: Station) {
        current = station
        trackTitle = nil
        state = .buffering
        activateSession()

        let item = AVPlayerItem(url: station.url)
        attachMetadataReader(to: item, stationID: station.id)
        itemObservation = item.observe(\.status) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in
                guard let self, self.player.currentItem === item else { return }
                self.state = .failed
                self.updateNowPlaying()
            }
        }

        player.replaceCurrentItem(with: item)
        player.play()
        updateNowPlaying()
    }

    func pause() {
        guard current != nil else { return }
        player.pause()
        state = .paused
        updateNowPlaying()
    }

    /// Resuming a live stream reconnects, so playback is live again instead of
    /// continuing from where the buffer stopped.
    func resume() {
        guard let current else { return }
        play(current)
    }

    func toggle() {
        if isPlaying { pause() } else { resume() }
    }

    /// Reconnects a stalled stream (the web app's Refresh button).
    func refresh() {
        resume()
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        current = nil
        trackTitle = nil
        state = .idle
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    func playNext() { step(by: 1) }
    func playPrevious() { step(by: -1) }

    private func step(by offset: Int) {
        let stations = StationStore.shared.stations
        guard !stations.isEmpty else { return }
        guard let current, let index = stations.firstIndex(where: { $0.id == current.id }) else {
            play(stations[0])
            return
        }
        play(stations[(index + offset + stations.count) % stations.count])
    }

    // MARK: - Player observation

    private func observePlayer() {
        playerObservation = player.observe(\.timeControlStatus) { [weak self] _, _ in
            Task { @MainActor in self?.timeControlStatusChanged() }
        }
    }

    private func timeControlStatusChanged() {
        guard current != nil, state != .failed else { return }
        switch player.timeControlStatus {
        case .playing:
            state = .playing
        case .waitingToPlayAtSpecifiedRate:
            state = .buffering
        case .paused:
            // A failed item also lands here; the item status observer reports that.
            if player.currentItem?.status != .failed { state = .paused }
        @unknown default:
            break
        }
        updateNowPlaying()
    }

    private func attachMetadataReader(to item: AVPlayerItem, stationID: String) {
        let reader = MetadataReader { [weak self] title in
            guard let self, self.current?.id == stationID else { return }
            let cleaned = title?.trimmingCharacters(in: .whitespacesAndNewlines)
            self.trackTitle = (cleaned?.isEmpty ?? true) ? nil : cleaned
            self.updateNowPlaying()
        }
        let output = AVPlayerItemMetadataOutput(identifiers: nil)
        output.setDelegate(reader, queue: .main)
        item.add(output)
        metadataReader = reader
    }

    // MARK: - Audio session

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {
            print("Audio session error: \(error)")
        }
    }

    private func observeAudioSession() {
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let info = note.userInfo
            let typeValue = info?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsValue = info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            Task { @MainActor in
                self?.handleInterruption(typeValue: typeValue, optionsValue: optionsValue)
            }
        }
    }

    private func handleInterruption(typeValue: UInt?, optionsValue: UInt) {
        guard let typeValue, let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }
        switch type {
        case .began:
            resumeAfterInterruption = isPlaying
            if isPlaying { pause() }
        case .ended:
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if resumeAfterInterruption, options.contains(.shouldResume) { resume() }
            resumeAfterInterruption = false
        @unknown default:
            break
        }
    }

    // MARK: - Remote commands and Now Playing

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playNext() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.playPrevious() }
            return .success
        }

        // Live radio cannot be scrubbed.
        center.changePlaybackPositionCommand.isEnabled = false
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
    }

    private func updateNowPlaying() {
        guard let current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: trackTitle ?? current.name,
            MPMediaItemPropertyArtist: trackTitle == nil ? current.subtitle : current.name,
            MPMediaItemPropertyAlbumTitle: current.name,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
        ]
        if let artwork = Self.artwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private static let artwork: MPMediaItemArtwork? = makeArtwork()

    /// Built outside the main actor: MediaPlayer calls the image handler on its own queue.
    private nonisolated static func makeArtwork() -> MPMediaItemArtwork? {
        guard let image = UIImage(named: "Artwork", in: .module, with: nil) else { return nil }
        return MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}

/// Receives the timed metadata of a stream and reports the song title.
private final class MetadataReader: NSObject, AVPlayerItemMetadataOutputPushDelegate {
    private let onTitle: @MainActor (String?) -> Void

    init(onTitle: @escaping @MainActor (String?) -> Void) {
        self.onTitle = onTitle
    }

    func metadataOutput(
        _ output: AVPlayerItemMetadataOutput,
        didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup],
        from track: AVPlayerItemTrack?
    ) {
        guard let items = groups.last?.items, !items.isEmpty else { return }
        let item = items.first { $0.commonKey == .commonKeyTitle } ?? items[0]
        let onTitle = self.onTitle
        Task { @MainActor in
            let title = try? await item.load(.stringValue)
            onTitle(title)
        }
    }
}
