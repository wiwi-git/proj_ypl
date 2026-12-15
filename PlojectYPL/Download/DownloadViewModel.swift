//
//  DownloadViewModel.swift
//  PlojectYPL
//

import Foundation
import Observation

/// 다운로드 화면의 상태 머신.
/// idle → searching → found → extracting → readyToDownload → downloading → completed
@Observable
@MainActor
final class DownloadViewModel {
    enum Phase: Equatable {
        case idle
        case searching
        /// 검색 완료, 오디오 추출 전
        case found(VideoInfo)
        /// 서버에서 오디오 추출 중 (상태 폴링)
        case extracting(VideoInfo)
        /// 추출 완료, 파일을 받을 수 있음
        case readyToDownload(VideoInfo)
        case downloading(VideoInfo, progress: Double)
        case completed(VideoInfo)
    }

    /// 상태 폴링 간격과 최대 대기 시간
    static let pollingInterval: Duration = .seconds(2)
    static let extractionTimeout: Duration = .seconds(20)

    private static let serverURLKey = "serverURL"
    private static let defaultServerURL = "http://192.168.0.33:3000"

    private(set) var phase: Phase = .idle
    var videoURLText = ""
    var serverURLText: String {
        didSet { UserDefaults.standard.set(serverURLText, forKey: Self.serverURLKey) }
    }

    init() {
        serverURLText = UserDefaults.standard.string(forKey: Self.serverURLKey) ?? Self.defaultServerURL
    }

    var video: VideoInfo? {
        switch phase {
        case .idle, .searching: nil
        case let .found(video), let .extracting(video), let .readyToDownload(video),
             let .downloading(video, _), let .completed(video): video
        }
    }

    var isBusy: Bool {
        switch phase {
        case .searching, .extracting, .downloading: true
        default: false
        }
    }

    var canSearch: Bool {
        !isBusy && !videoURLText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    // MARK: - Actions

    func search() async {
        guard canSearch, let client = makeClient() else { return }
        guard let videoURL = Self.httpURL(from: videoURLText) else {
            ToastManager.shared.show("media 주소를 확인해주세요")
            return
        }

        phase = .searching
        do {
            phase = .found(try await client.fetchVideoInfo(for: videoURL))
        } catch {
            phase = .idle
            showError(error)
        }
    }

    func extractAudio() async {
        guard case let .found(video) = phase, let client = makeClient() else { return }

        phase = .extracting(video)
        do {
            try await client.requestAudioExtraction(jobId: video.jobId)
            try await waitForExtraction(jobId: video.jobId, client: client)
            phase = .readyToDownload(video)
            ToastManager.shared.show("변환 완료! 다운로드할 수 있어요")
        } catch {
            phase = .found(video)
            showError(error)
        }
    }

    func download() async {
        guard case let .readyToDownload(video) = phase, let client = makeClient() else { return }

        phase = .downloading(video, progress: 0)
        do {
            let request = try client.fileDownloadRequest(jobId: video.jobId)
            let file = try await FileDownloader.download(request) { progress in
                Task { @MainActor [weak self] in
                    self?.updateDownloadProgress(progress)
                }
            }
            let title = video.title ?? "audio"
            try MusicLibrary.importFile(at: file, title: title)
            phase = .completed(video)
            ToastManager.shared.show("다운로드 완료: \(title)")
        } catch {
            phase = .readyToDownload(video)
            showError(error)
        }
    }

    /// 다른 곡을 받기 위해 처음 상태로
    func reset() {
        phase = .idle
        videoURLText = ""
    }

    // MARK: - Private

    private func updateDownloadProgress(_ progress: Double) {
        guard case let .downloading(video, _) = phase else { return }
        phase = .downloading(video, progress: progress)
    }

    /// 완료될 때까지 상태를 폴링한다. 일시적인 네트워크 오류는 무시하고 타임아웃까지 계속 시도한다.
    private func waitForExtraction(jobId: String, client: DownloadAPIClient) async throws {
        let deadline = ContinuousClock.now + Self.extractionTimeout
        while ContinuousClock.now < deadline {
            try await Task.sleep(for: Self.pollingInterval)
            switch try? await client.fetchExtractionState(jobId: jobId) {
            case .completed:
                return
            case .failed:
                throw ExtractionError.failed
            default:
                continue
            }
        }
        throw ExtractionError.timeout
    }

    private enum ExtractionError: LocalizedError {
        case failed, timeout

        var errorDescription: String? {
            switch self {
            case .failed: "오디오 변환 작업이 실패했습니다"
            case .timeout: "변환 요청 시간이 초과되었습니다"
            }
        }
    }

    private func makeClient() -> DownloadAPIClient? {
        guard let url = Self.httpURL(from: serverURLText) else {
            ToastManager.shared.show("서버 주소를 확인해주세요")
            return nil
        }
        return DownloadAPIClient(baseURL: url)
    }

    private func showError(_ error: Error) {
        print("다운로드 오류: \(error)")
        let message = (error as? URLError) != nil ? "서버에 연결할 수 없습니다" : error.localizedDescription
        ToastManager.shared.show(message, duration: 3)
    }

    private static func httpURL(from text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              url.host() != nil
        else { return nil }
        return url
    }
}
