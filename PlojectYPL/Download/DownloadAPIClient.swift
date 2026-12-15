//
//  DownloadAPIClient.swift
//  PlojectYPL
//
//  로컬 downloader 서버와 통신하는 부분. 서버 API가 바뀌면 이 파일만 고치면 된다.
//
//  흐름:
//    1. GET  music-download/thumbnail?url=  → 영상 정보 + jobId
//    2. POST music-download/audio    {jobId} → 서버에서 오디오 추출 시작
//    3. GET  music-download/state?jobId=    → 추출 상태 폴링
//    4. POST music-download/download {jobId} → mp3 파일 다운로드 (FileDownloader)
//

import Foundation

// MARK: - Models

/// 서버 공통 응답 형식
/// ```json
/// { "statusCode": 200, "message": "success", "content": { ... } }
/// ```
struct APIResponse<Content: Decodable>: Decodable {
    let statusCode: Int?
    let message: String?
    let content: Content?
}

/// content를 쓰지 않는 응답용. 어떤 값이 와도 디코딩에 성공한다.
struct IgnoredContent: Decodable {
    init(from decoder: Decoder) throws {}
}

/// 1번 응답의 content
struct VideoInfo: Decodable, Equatable {
    let jobId: String
    let title: String?
    let author: String?
    let thumbnail: String?

    var thumbnailURL: URL? { thumbnail.flatMap(URL.init(string:)) }
}

/// 3번 응답의 content.state
enum ExtractionState: Int {
    case searching = 0
    case extracting = 1
    case completed = 2
    case failed = 3
}

private struct JobStateContent: Decodable {
    let state: Int?
}

private struct JobRequest: Encodable {
    let jobId: String
}

enum DownloadAPIError: LocalizedError {
    case server(status: Int, message: String?)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case let .server(status, message):
            message ?? "서버 오류 (\(status))"
        case .invalidResponse:
            "서버 응답을 해석할 수 없습니다"
        }
    }
}

// MARK: - Client

struct DownloadAPIClient {
    let baseURL: URL

    /// 서버가 꺼져 있을 때 기본값(60초)만큼 기다리지 않도록
    static let requestTimeout: TimeInterval = 15

    private var session: URLSession { .shared }

    func fetchVideoInfo(for videoURL: URL) async throws -> VideoInfo {
        let url = baseURL
            .appending(path: "music-download/thumbnail")
            .appending(queryItems: [URLQueryItem(name: "url", value: videoURL.absoluteString)])
        let response: APIResponse<VideoInfo> = try await send(URLRequest(url: url, timeoutInterval: Self.requestTimeout))
        guard let content = response.content else { throw DownloadAPIError.invalidResponse }
        return content
    }

    func requestAudioExtraction(jobId: String) async throws {
        let _: APIResponse<IgnoredContent> = try await send(
            jsonPost(path: "music-download/audio", body: JobRequest(jobId: jobId))
        )
    }

    /// 알 수 없는 state 값이면 nil
    func fetchExtractionState(jobId: String) async throws -> ExtractionState? {
        let url = baseURL
            .appending(path: "music-download/state")
            .appending(queryItems: [URLQueryItem(name: "jobId", value: jobId)])
        let response: APIResponse<JobStateContent> = try await send(URLRequest(url: url, timeoutInterval: Self.requestTimeout))
        return response.content?.state.flatMap(ExtractionState.init(rawValue:))
    }

    /// 실제 파일 다운로드는 진행률이 필요해서 `FileDownloader`가 이 요청으로 처리한다.
    func fileDownloadRequest(jobId: String) throws -> URLRequest {
        try jsonPost(path: "music-download/download", body: JobRequest(jobId: jobId))
    }

    /// 에러 응답 본문에서 서버 메시지를 꺼낸다.
    static func errorMessage(from data: Data) -> String? {
        (try? JSONDecoder().decode(APIResponse<IgnoredContent>.self, from: data))?.message
    }

    // MARK: - Private

    private func jsonPost(path: String, body: some Encodable) throws -> URLRequest {
        var request = URLRequest(url: baseURL.appending(path: path), timeoutInterval: Self.requestTimeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return request
    }

    /// 2xx가 아니면 서버 message를 담아 throw 한다.
    private func send<Content: Decodable>(_ request: URLRequest) async throws -> APIResponse<Content> {
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0

        guard (200..<300).contains(status) else {
            throw DownloadAPIError.server(status: status, message: Self.errorMessage(from: data))
        }
        do {
            return try JSONDecoder().decode(APIResponse<Content>.self, from: data)
        } catch {
            print("디코딩 실패: \(error)")
            throw DownloadAPIError.invalidResponse
        }
    }
}
