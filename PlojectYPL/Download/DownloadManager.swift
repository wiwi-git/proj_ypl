//
//  DownloadManager.swift
//  PlojectYPL
//

import AVFoundation
import Observation

/// 다운로드 목록의 한 줄
struct DownloadItem: Identifiable, Equatable {
    enum State: Equatable {
        /// progress가 nil이면 서버가 크기를 알려주지 않은 것
        case downloading(progress: Double?)
        /// 받은 파일이 재생 가능한지 확인하고 라이브러리로 옮기는 중
        case importing
        case completed(fileURL: URL)
        /// canRetry: 네트워크 문제처럼 다시 받으면 될 수도 있는 실패인지
        case failed(message: String, canRetry: Bool = true)
    }

    let id: UUID
    var candidate: DownloadCandidate
    var state: State
    var receivedBytes: Int64 = 0

    var isActive: Bool {
        switch state {
        case .downloading, .importing: true
        case .completed, .failed: false
        }
    }
}

/// 세션 작업(`taskDescription`)에 붙여두는 정보.
/// 앱이 완전히 꺼졌다가 다운로드 완료로 다시 깨어나도 어떤 파일이었는지 알 수 있다.
struct DownloadTaskInfo: Codable, Sendable {
    let id: UUID
    let candidate: DownloadCandidate

    init(id: UUID, candidate: DownloadCandidate) {
        self.id = id
        self.candidate = candidate
    }

    init?(task: URLSessionTask) {
        guard let data = task.taskDescription?.data(using: .utf8),
              let info = try? JSONDecoder().decode(Self.self, from: data)
        else { return nil }
        self = info
    }

    var encoded: String? {
        (try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) }
    }
}

/// 백그라운드 URLSession으로 파일을 받아 라이브러리에 넣는다.
///
/// 흐름: `enqueue` → (앱을 내려도 시스템이 계속 받음) → 완료 시 파일 앞부분으로 형식 판단
/// → 재생 가능한지 검사 → `MusicLibrary`로 이동 → `libraryRevision` 증가
@Observable
@MainActor
final class DownloadManager {
    static let shared = DownloadManager()
    static let sessionIdentifier = (Bundle.main.bundleIdentifier ?? "PlojectYPL") + ".downloads"

    /// 최근 것이 위
    private(set) var items: [DownloadItem] = []
    /// 라이브러리에 새 파일이 들어올 때마다 1씩 증가. 화면은 이걸 보고 목록을 다시 읽는다.
    private(set) var libraryRevision = 0

    /// 앱이 백그라운드에서 깨어났을 때 시스템이 준 완료 콜백 (`AppDelegate`가 넣어줌)
    @ObservationIgnored var backgroundCompletionHandler: (() -> Void)?

    @ObservationIgnored private let sessionDelegate = SessionDelegate()
    @ObservationIgnored private var session: URLSession!
    @ObservationIgnored private var tasks: [UUID: URLSessionTask] = [:]
    @ObservationIgnored private var pendingImports: [UUID: Task<Void, Never>] = [:]

    private init() {
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        session = URLSession(configuration: configuration, delegate: sessionDelegate, delegateQueue: queue)

        sessionDelegate.onEvent = { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }
        Task { await restoreRunningTasks() }
    }

    /// 출처 식별자로 가장 최근 다운로드를 찾는다 (음악 서버 곡의 진행 상태 표시용)
    func item(sourceID: String) -> DownloadItem? {
        items.first { $0.candidate.sourceID == sourceID }
    }

    // MARK: - Actions

    func enqueue(_ candidate: DownloadCandidate) {
        let info = DownloadTaskInfo(id: UUID(), candidate: candidate)
        let task = session.downloadTask(with: candidate.url)
        task.taskDescription = info.encoded
        tasks[info.id] = task
        items.insert(DownloadItem(id: info.id, candidate: candidate, state: .downloading(progress: nil)), at: 0)
        task.resume()
    }

    /// 받는 중이면 취소하고, 목록에서 지운다. (라이브러리에 들어간 파일은 지우지 않는다)
    func remove(_ id: UUID) {
        tasks.removeValue(forKey: id)?.cancel()
        items.removeAll { $0.id == id }
    }

    func retry(_ id: UUID) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        remove(id)
        enqueue(item.candidate)
    }

    func clearFinished() {
        items.removeAll { !$0.isActive }
    }

    // MARK: - Session events

    private func handle(_ event: SessionDelegate.Event) {
        switch event {
        case let .progress(info, received, expected):
            let progress = expected > 0 ? min(Double(received) / Double(expected), 1) : nil
            updateItem(info) { item in
                // 너무 잦은 화면 갱신을 막는다: 1% 단위로만 반영
                if case let .downloading(old?) = item.state, let progress, progress - old < 0.01, progress < 1 {
                    return
                }
                item.state = .downloading(progress: progress)
                item.receivedBytes = received
            }

        case let .finished(info, file, failure, retryable, cancelled):
            tasks.removeValue(forKey: info.id)
            if cancelled {
                items.removeAll { $0.id == info.id }
            } else if let file {
                updateItem(info) { $0.state = .importing }
                pendingImports[info.id] = Task {
                    await importDownloadedFile(file, info: info)
                    pendingImports[info.id] = nil
                }
            } else {
                updateItem(info) { $0.state = .failed(message: failure ?? "알 수 없는 오류", canRetry: retryable) }
            }

        case .allEventsDelivered:
            // 백그라운드에서 깨어난 경우: 라이브러리 저장까지 끝낸 뒤 시스템에 알린다
            let imports = Array(pendingImports.values)
            Task {
                for task in imports { await task.value }
                backgroundCompletionHandler?()
                backgroundCompletionHandler = nil
            }
        }
    }

    /// 목록에 없으면(앱이 꺼졌다 깨어난 경우) 만들어서 고친다
    private func updateItem(_ info: DownloadTaskInfo, _ change: (inout DownloadItem) -> Void) {
        if let index = items.firstIndex(where: { $0.id == info.id }) {
            change(&items[index])
        } else {
            var item = DownloadItem(id: info.id, candidate: info.candidate, state: .downloading(progress: nil))
            change(&item)
            items.insert(item, at: 0)
        }
    }

    private func restoreRunningTasks() async {
        for task in await session.allTasks {
            guard let info = DownloadTaskInfo(task: task) else {
                task.cancel()
                continue
            }
            tasks[info.id] = task
            let expected = task.countOfBytesExpectedToReceive
            updateItem(info) { item in
                item.receivedBytes = task.countOfBytesReceived
                item.state = .downloading(progress: expected > 0 ? Double(task.countOfBytesReceived) / Double(expected) : nil)
            }
        }
    }

    // MARK: - Import

    private func importDownloadedFile(_ file: URL, info: DownloadTaskInfo) async {
        guard await Self.isPlayableAudio(file) else {
            try? FileManager.default.removeItem(at: file)
            updateItem(info) { $0.state = .failed(message: DownloadError.unsupportedFormat.errorDescription ?? "", canRetry: false) }
            return
        }

        let name = await Self.titleTag(of: file) ?? info.candidate.name
        do {
            let destination = try MusicLibrary.importFile(at: file, name: name, fileExtension: file.pathExtension)
            updateItem(info) { item in
                item.candidate.name = destination.deletingPathExtension().lastPathComponent
                item.state = .completed(fileURL: destination)
            }
            libraryRevision += 1
            ToastManager.shared.show("다운로드 완료: \(name)")
        } catch {
            try? FileManager.default.removeItem(at: file)
            updateItem(info) { $0.state = .failed(message: "저장 실패: \(error.localizedDescription)") }
        }
    }

    private static func isPlayableAudio(_ url: URL) async -> Bool {
        let asset = AVURLAsset(url: url)
        guard (try? await asset.load(.isPlayable)) == true else { return false }
        let audioTracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        return !audioTracks.isEmpty
    }

    private static func titleTag(of url: URL) async -> String? {
        let metadata = (try? await AVURLAsset(url: url).load(.commonMetadata)) ?? []
        guard let item = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierTitle).first,
              let title = try? await item.load(.stringValue)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty
        else { return nil }
        return title
    }
}

/// URLSession 콜백을 받아 `DownloadManager`(메인 액터)로 넘긴다.
/// 받은 임시 파일은 콜백이 끝나면 지워지므로 `didFinishDownloadingTo` 안에서 바로 옮긴다.
private final class SessionDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case progress(DownloadTaskInfo, received: Int64, expected: Int64)
        case finished(DownloadTaskInfo, file: URL?, failure: String?, retryable: Bool, cancelled: Bool)
        case allEventsDelivered
    }

    var onEvent: (@Sendable (Event) -> Void)?

    /// 작업별 결과. 세션의 delegate 큐(직렬)에서만 건드린다.
    private var results: [Int: Result<URL, DownloadError>] = [:]

    private static let stagingDirectory: URL = {
        let url = FileManager.default.temporaryDirectory.appending(path: "downloads", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard let info = DownloadTaskInfo(task: downloadTask) else { return }
        onEvent?(.progress(info, received: totalBytesWritten, expected: totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        results[downloadTask.taskIdentifier] = stage(location, task: downloadTask)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        let result = results.removeValue(forKey: task.taskIdentifier)
        guard let info = DownloadTaskInfo(task: task) else { return }

        if let error {
            let cancelled = (error as? URLError)?.code == .cancelled
            onEvent?(.finished(info, file: nil, failure: DownloadError.message(for: error), retryable: true, cancelled: cancelled))
            return
        }
        switch result {
        case let .success(file):
            onEvent?(.finished(info, file: file, failure: nil, retryable: false, cancelled: false))
        case let .failure(error):
            onEvent?(.finished(info, file: nil, failure: error.errorDescription, retryable: error.isRetryable, cancelled: false))
        case nil:
            onEvent?(.finished(info, file: nil, failure: "파일을 받지 못했습니다", retryable: true, cancelled: false))
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        onEvent?(.allEventsDelivered)
    }

    /// 상태 코드와 파일 내용을 확인하고, 맞는 확장자를 붙여 임시 폴더로 옮긴다.
    private func stage(_ location: URL, task: URLSessionDownloadTask) -> Result<URL, DownloadError> {
        let response = task.response as? HTTPURLResponse
        if let response, !(200..<300).contains(response.statusCode) {
            return .failure(.http(status: response.statusCode))
        }

        let fileExtension: String?
        switch AudioFormat.sniff(fileAt: location) {
        case let .audio(ext):
            fileExtension = ext
        case .html:
            // 서버가 audio/mpeg라고 해도 내용이 HTML이면 웹페이지(또는 오류 페이지)를 받은 것
            return .failure(.notAudio(contentType: "text/html"))
        case .unknown:
            // 앞부분으로 모르면 이름 → 미리 확인한 정보 → MIME 순으로 추정
            fileExtension = response?.suggestedFilename.flatMap(AudioFormat.fileExtension(forName:))
                ?? DownloadTaskInfo(task: task)?.candidate.fileExtension
                ?? response?.mimeType.flatMap { AudioFormat.fileExtension(forMIMEType: $0.lowercased()) }
        }
        guard let fileExtension else { return .failure(.unsupportedFormat) }

        let destination = Self.stagingDirectory.appending(path: "\(UUID().uuidString).\(fileExtension)")
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            return .success(destination)
        } catch {
            return .failure(.unsupportedFormat)
        }
    }
}
