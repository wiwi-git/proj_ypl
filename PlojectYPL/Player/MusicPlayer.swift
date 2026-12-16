//
//  MusicPlayer.swift
//  PlojectYPL
//
//  Created by 위대연 on 11/26/24.
//

import AVFoundation
import Observation

/// 재생 상태를 가진 단일 객체. 화면들은 `@Environment(MusicPlayer.self)`로 꺼내 쓴다.
/// 잠금화면/제어센터 연동은 `MusicPlayer+RemoteControl.swift`에 있다.
@Observable
@MainActor
final class MusicPlayer: NSObject {
    private(set) var tracks: [Track] = []
    private(set) var currentIndex: Int?
    private(set) var isPlaying = false
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var playMode: PlayMode = .normal

    @ObservationIgnored private var audioPlayer: AVAudioPlayer?
    @ObservationIgnored private var progressTimer: Timer?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?

    var currentTrack: Track? {
        guard let currentIndex, tracks.indices.contains(currentIndex) else { return nil }
        return tracks[currentIndex]
    }

    /// 0...1 사이 재생 위치
    var progress: Double {
        duration > 0 ? min(currentTime / duration, 1) : 0
    }

    override init() {
        super.init()
        configureAudioSession()
        configureRemoteCommands()
    }

    // MARK: - Library

    /// 폴더를 다시 읽는다. 지금 재생 중인 곡이 목록에 남아 있으면 그대로 이어서 재생한다.
    func reloadLibrary() async {
        let playingURL = currentTrack?.url
        tracks = await MusicLibrary.loadTracks()
        currentIndex = playingURL.flatMap { url in tracks.firstIndex { $0.url == url } }
        if currentIndex == nil {
            stop()
        } else {
            updateNowPlayingInfo()  // 제목을 고쳤으면 잠금화면에도 반영
        }
    }

    /// 제목·아티스트를 고친다. 비워두면 파일에 든 원래 값으로 돌아간다.
    func editTrack(_ track: Track, title: String, artist: String) async {
        MusicLibrary.saveEdit(for: track.url, title: title, artist: artist)
        await reloadLibrary()
    }

    func resetTrackEdit(_ track: Track) async {
        MusicLibrary.removeEdit(for: track.url)
        await reloadLibrary()
    }

    /// 파일을 지운다. 재생 중인 곡이면 재생을 멈춘다.
    func deleteTrack(_ track: Track) async {
        if currentTrack?.url == track.url {
            stop()
            currentIndex = nil
        }
        do {
            try MusicLibrary.delete(track.url)
            ToastManager.shared.show("삭제했습니다: \(track.title)")
        } catch {
            ToastManager.shared.show("삭제하지 못했습니다")
        }
        await reloadLibrary()
    }

    // MARK: - Playback

    func play(at index: Int) {
        guard tracks.indices.contains(index) else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: tracks[index].url)
            player.delegate = self
            player.prepareToPlay()

            audioPlayer?.stop()
            audioPlayer = player
            currentIndex = index
            duration = player.duration
            currentTime = 0
            resume()
        } catch {
            print("재생 실패: \(error)")
            ToastManager.shared.show("재생할 수 없는 파일입니다")
        }
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else if audioPlayer != nil {
            resume()
        } else if !tracks.isEmpty {
            play(at: currentIndex ?? 0)
        }
    }

    func resume() {
        guard let audioPlayer else { return }
        audioPlayer.play()
        isPlaying = true
        startProgressTimer()
        updateNowPlayingInfo()
    }

    func pause() {
        audioPlayer?.pause()
        isPlaying = false
        stopProgressTimer()
        syncCurrentTime()
        updateNowPlayingInfo()
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        currentTime = 0
        duration = 0
        stopProgressTimer()
        updateNowPlayingInfo()
    }

    func seek(to time: TimeInterval) {
        guard let audioPlayer else { return }
        audioPlayer.currentTime = time
        currentTime = time
        updateNowPlayingInfo()
    }

    /// 다음 곡. 마지막 곡에서는 `normal` 모드면 멈추고(false), 반복 모드면 처음으로 간다.
    @discardableResult
    func playNext() -> Bool {
        guard let currentIndex, !tracks.isEmpty else { return false }
        if currentIndex + 1 < tracks.count {
            play(at: currentIndex + 1)
        } else if playMode != .normal {
            play(at: 0)
        } else {
            return false
        }
        return true
    }

    /// 이전 곡. 3초 넘게 재생했으면 곡의 처음으로 돌아간다.
    @discardableResult
    func playPrevious() -> Bool {
        guard let currentIndex, !tracks.isEmpty else { return false }
        if currentTime > 3 {
            seek(to: 0)
        } else if currentIndex > 0 {
            play(at: currentIndex - 1)
        } else if playMode != .normal {
            play(at: tracks.count - 1)
        } else {
            seek(to: 0)
        }
        return true
    }

    func cyclePlayMode() {
        playMode = playMode.next
    }

    // MARK: - Private

    private func handleTrackFinished() {
        switch playMode {
        case .loopOne:
            if let currentIndex { play(at: currentIndex) }
        case .normal, .loopAll:
            if !playNext() {
                // 목록 끝: 첫 위치로 돌려놓고 일시정지 상태로 둔다
                pause()
                seek(to: 0)
            }
        }
    }

    private func configureAudioSession() {
        do {
            // options에 .mixWithOthers를 넣으면 잠금화면 컨트롤이 나타나지 않는다
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("audioSession 설정 오류: \(error)")
        }

        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo
            let type = (info?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            let options = AVAudioSession.InterruptionOptions(
                rawValue: info?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            )
            MainActor.assumeIsolated {
                self?.handleInterruption(type: type, options: options)
            }
        }
    }

    /// 전화 등으로 끊기면 멈추고, 끝났을 때 시스템이 재개를 권하면 다시 재생한다.
    private func handleInterruption(type: AVAudioSession.InterruptionType?, options: AVAudioSession.InterruptionOptions) {
        switch type {
        case .began:
            if isPlaying { pause() }
        case .ended:
            if options.contains(.shouldResume) { resume() }
        default:
            break
        }
    }

    private func startProgressTimer() {
        stopProgressTimer()
        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.syncCurrentTime()
            }
        }
        // .common 모드: 목록을 스크롤하거나 슬라이더를 끄는 동안에도 멈추지 않게
        RunLoop.main.add(timer, forMode: .common)
        progressTimer = timer
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func syncCurrentTime() {
        currentTime = audioPlayer?.currentTime ?? 0
    }
}

extension MusicPlayer: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.handleTrackFinished()
        }
    }
}
