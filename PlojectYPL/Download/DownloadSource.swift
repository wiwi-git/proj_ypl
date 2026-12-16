//
//  DownloadSource.swift
//  PlojectYPL
//

import Foundation

/// 내려받을 파일 하나의 정보. 출처(`DownloadSource`)가 만들고 `DownloadManager`가 받는다.
struct DownloadCandidate: Codable, Equatable, Sendable {
    /// 실제로 GET 할 파일 주소
    let url: URL
    /// 확장자 없는 표시용 이름
    var name: String
    /// 추정한 확장자 (`MusicLibrary.supportedExtensions` 중 하나). 모르면 nil, 받은 뒤 파일 내용으로 다시 판단한다.
    var fileExtension: String?
    var contentType: String?
    var expectedBytes: Int64?
    /// 출처 안에서의 식별자 (예: "subsonic:곡id"). 같은 곡이 받는 중인지 찾을 때 쓴다.
    var sourceID: String? = nil
}

/// 입력한 주소를 "받을 파일"로 바꿔주는 곳 (직접 링크용).
/// 음악 서버(Subsonic)는 곡 목록에서 고르므로 이 프로토콜 대신
/// `SubsonicClient.downloadCandidate(for:)`가 바로 `DownloadCandidate`를 만든다.
protocol DownloadSource {
    func resolve(_ input: URL) async throws -> DownloadCandidate
}

enum DownloadError: LocalizedError, Equatable {
    case invalidURL
    case notAudio(contentType: String?)
    case unsupportedFormat
    case http(status: Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "http 또는 https 주소를 입력해주세요"
        case let .notAudio(contentType):
            if let contentType, contentType.contains("html") {
                "웹페이지 주소입니다. 음악 파일을 직접 가리키는 링크가 필요해요"
            } else {
                "음악 파일 링크가 아닙니다" + (contentType.map { " (\($0))" } ?? "")
            }
        case .unsupportedFormat:
            "iPhone에서 재생할 수 없는 형식입니다 (mp3, m4a, aac, wav, aiff만 가능)"
        case let .http(status):
            "서버 응답 오류 (\(status))"
        }
    }

    /// 다시 시도하면 될 수도 있는 오류인지 (형식 문제는 몇 번을 받아도 같다)
    var isRetryable: Bool {
        switch self {
        case .invalidURL, .notAudio, .unsupportedFormat: false
        case let .http(status): status == 408 || status == 429 || status >= 500
        }
    }

    /// 사용자에게 보여줄 문장
    static func message(for error: Error) -> String {
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet: return "인터넷에 연결되어 있지 않습니다"
            case .timedOut: return "응답 시간이 초과되었습니다"
            case .cannotFindHost, .cannotConnectToHost: return "서버에 연결할 수 없습니다"
            case .appTransportSecurityRequiresSecureConnection: return "https 주소만 받을 수 있습니다 (집 서버 http는 가능)"
            default: return "네트워크 오류: \(error.localizedDescription)"
            }
        }
        return error.localizedDescription
    }
}

/// 음악 파일을 직접 가리키는 링크. HEAD 요청으로 형식·크기·이름을 미리 확인한다.
struct DirectLinkSource: DownloadSource {
    static let timeout: TimeInterval = 15

    func resolve(_ input: URL) async throws -> DownloadCandidate {
        guard let scheme = input.scheme?.lowercased(), ["http", "https"].contains(scheme), input.host() != nil else {
            throw DownloadError.invalidURL
        }
        // 주소만 봐도 못 쓰는 형식이면 서버에 묻지 않고 바로 거절
        if AudioFormat.isUnsupportedAudio(name: input.lastPathComponent) {
            throw DownloadError.unsupportedFormat
        }

        var candidate = DownloadCandidate(
            url: input,
            name: AudioFormat.baseName(of: input.lastPathComponent) ?? "audio",
            fileExtension: AudioFormat.fileExtension(forName: input.lastPathComponent)
        )

        var request = URLRequest(url: input, timeoutInterval: Self.timeout)
        request.httpMethod = "HEAD"
        let (_, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else { return candidate }
        // HEAD를 지원하지 않는 서버도 있다. 그럴 땐 주소만 보고 받은 뒤에 판단한다.
        if [405, 501].contains(http.statusCode) { return candidate }
        guard (200..<300).contains(http.statusCode) else {
            throw DownloadError.http(status: http.statusCode)
        }

        let mimeType = http.mimeType?.lowercased()
        if let mimeType, AudioFormat.isClearlyNotAudio(mimeType: mimeType) {
            throw DownloadError.notAudio(contentType: mimeType)
        }
        if let mimeType, AudioFormat.isUnsupportedAudio(mimeType: mimeType) {
            throw DownloadError.unsupportedFormat
        }
        if let suggested = http.suggestedFilename, AudioFormat.isUnsupportedAudio(name: suggested) {
            throw DownloadError.unsupportedFormat
        }

        candidate.contentType = mimeType
        candidate.expectedBytes = http.expectedContentLength > 0 ? http.expectedContentLength : nil
        // suggestedFilename: Content-Disposition이 있으면 그 이름, 없으면 주소 끝부분
        if let suggested = http.suggestedFilename {
            candidate.name = AudioFormat.baseName(of: suggested) ?? candidate.name
            candidate.fileExtension = AudioFormat.fileExtension(forName: suggested) ?? candidate.fileExtension
        }
        if candidate.fileExtension == nil, let mimeType {
            candidate.fileExtension = AudioFormat.fileExtension(forMIMEType: mimeType)
        }
        return candidate
    }
}
