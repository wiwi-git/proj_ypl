//
//  MusicPlayer+RemoteControl.swift
//  PlojectYPL
//

import MediaPlayer

/// 잠금화면 / 제어센터 / 이어폰 버튼 연동
extension MusicPlayer {
    func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.addTarget { [weak self] _ in
            self?.onMain { $0.togglePlayPauseIfPaused() } ?? .commandFailed
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.onMain { $0.pause() } ?? .commandFailed
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.onMain { $0.togglePlayPause() } ?? .commandFailed
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            self?.onMain { $0.playNext() } ?? .commandFailed
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            self?.onMain { $0.playPrevious() } ?? .commandFailed
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            return self?.onMain { $0.seek(to: position) } ?? .commandFailed
        }
    }

    /// 현재 곡 정보와 재생 위치를 잠금화면에 반영한다.
    func updateNowPlayingInfo() {
        let center = MPNowPlayingInfoCenter.default()
        guard let track = currentTrack, duration > 0 else {
            center.nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let artwork = track.artwork {
            info[MPMediaItemPropertyArtwork] = Self.makeArtwork(artwork)
        }
        center.nowPlayingInfo = info
    }

    // MARK: - Private

    private func togglePlayPauseIfPaused() {
        if !isPlaying { togglePlayPause() }
    }

    /// 리모트 커맨드는 메인 스레드에서 들어오지만, 혹시 몰라 메인으로 넘겨서 처리한다.
    private nonisolated func onMain(_ action: @escaping @MainActor (MusicPlayer) -> Void) -> MPRemoteCommandHandlerStatus {
        Task { @MainActor in action(self) }
        return .success
    }

    /// 아트워크 요청 클로저는 백그라운드에서 불리므로 MainActor 밖에서 만들어야 한다.
    private nonisolated static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
