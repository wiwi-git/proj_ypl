//
//  FileDownloader.swift
//  PlojectYPL
//
//  Created by 위대연 on 7/8/26.
//

import Foundation

/// 진행률을 알려주며 파일 하나를 내려받는 일회용 다운로더.
/// 받은 파일은 앱의 임시 폴더로 옮겨서 그 URL을 돌려준다. (라이브러리로 옮기는 건 호출한 쪽 몫)
final class FileDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double) -> Void
    // 아래 상태는 세션의 delegate 큐(직렬)에서만 건드린다
    private var continuation: CheckedContinuation<URL, Error>?
    private var downloadedFile: URL?
    private var failure: Error?

    private init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    static func download(
        _ request: URLRequest,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        try await FileDownloader(onProgress: onProgress).start(request)
    }

    private func start(_ request: URLRequest) async throws -> URL {
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            session.downloadTask(with: request).resume()
        }
    }

    // MARK: - URLSessionDownloadDelegate

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        // location은 이 메서드가 끝나면 삭제되므로 여기서 바로 옮겨야 한다
        if let http = downloadTask.response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let message = (try? Data(contentsOf: location)).flatMap(DownloadAPIClient.errorMessage(from:))
            failure = DownloadAPIError.server(status: http.statusCode, message: message)
            return
        }

        let destination = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            downloadedFile = destination
        } catch {
            failure = error
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error ?? failure {
            continuation?.resume(throwing: error)
        } else if let downloadedFile {
            continuation?.resume(returning: downloadedFile)
        } else {
            continuation?.resume(throwing: URLError(.unknown))
        }
        continuation = nil
    }
}
