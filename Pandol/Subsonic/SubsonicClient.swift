//
//  SubsonicClient.swift
//  Pandol
//
//  Subsonic REST API 클라이언트. http://www.subsonic.org/pages/api.jsp
//  인증 두 가지:
//  - 비밀번호: 요청마다 새 salt를 만들고 t = md5(비밀번호 + salt)를 보낸다 (비밀번호 자체는 보내지 않음).
//  - API 키: OpenSubsonic `apiKey` 확장. 키만 보내고 u·t·s는 보내지 않는다 (같이 보내면 오류 43).
//

import CryptoKit
import Foundation

enum SubsonicError: LocalizedError {
    case server(code: Int, message: String?)
    case http(status: Int)
    case notSubsonic

    var errorDescription: String? {
        switch self {
        case let .server(code, message):
            switch code {
            case 40: "아이디 또는 비밀번호가 틀렸습니다"
            case 41: "이 서버는 비밀번호(토큰) 인증을 지원하지 않습니다. API 키로 등록해보세요"
            case 42: "이 서버는 이 인증 방식을 지원하지 않습니다"
            case 43: "인증 정보가 겹쳐서 보내졌습니다"
            case 44: "API 키가 틀렸거나 취소되었습니다"
            case 50: "이 계정에는 권한이 없습니다"
            case 70: "서버에서 찾을 수 없습니다"
            default: message ?? "서버 오류 (\(code))"
            }
        case let .http(status):
            status == 404 ? "Subsonic API를 찾을 수 없습니다. 서버 주소를 확인해주세요" : "서버 응답 오류 (\(status))"
        case .notSubsonic:
            "Subsonic 호환 서버가 아닙니다"
        }
    }
}

struct SubsonicClient {
    static let apiVersion = "1.16.1"
    static let clientName = "Pandol"
    /// 라즈베리파이 같은 느린 서버를 고려해 넉넉하게
    static let timeout: TimeInterval = 30

    let server: SubsonicServer
    /// 비밀번호 방식이면 비밀번호, API 키 방식이면 API 키
    let secret: String
    /// 앨범아트 주소용 고정 salt. 매번 바뀌면 주소가 달라져 화면이 다시 그려질 때마다 이미지를 새로 받는다.
    private let imageSalt = SubsonicClient.makeSalt()

    init(server: SubsonicServer, secret: String) {
        self.server = server
        self.secret = secret
    }

    // MARK: - API

    /// 연결 · 인증 확인
    func ping() async throws {
        let _: PingPayload = try await get("ping")
    }

    func artists() async throws -> [SubsonicArtist] {
        let payload: ArtistsPayload = try await get("getArtists")
        return (payload.artists?.index ?? []).flatMap { $0.artist ?? [] }
    }

    func albums(ofArtist artistID: String) async throws -> [SubsonicAlbum] {
        let payload: ArtistPayload = try await get("getArtist", ["id": artistID])
        return (payload.artist?.album ?? []).sorted { ($0.year ?? 0, $0.name) < ($1.year ?? 0, $1.name) }
    }

    func songs(inAlbum albumID: String) async throws -> [SubsonicSong] {
        let payload: AlbumPayload = try await get("getAlbum", ["id": albumID])
        return payload.album?.song ?? []
    }

    func search(_ query: String) async throws -> SubsonicSearchResult {
        let payload: SearchPayload = try await get("search3", [
            "query": query, "artistCount": "10", "albumCount": "20", "songCount": "50",
        ])
        let result = payload.searchResult3
        return SubsonicSearchResult(artists: result?.artist ?? [], albums: result?.album ?? [], songs: result?.song ?? [])
    }

    func coverArtURL(_ coverArtID: String, size: Int = 300) -> URL {
        url("getCoverArt", ["id": coverArtID, "size": String(size)], salt: imageSalt)
    }

    /// 곡 하나를 받을 정보. 항상 원본 파일(`download`)을 받는다.
    /// 집 서버(라즈베리파이)는 실시간 변환을 꺼두므로 `stream`의 형식 변환은 쓰지 않는다.
    /// iOS가 못 읽는 원본(flac, opus …)은 `isNativelyPlayable`로 걸러서 받기 버튼을 막는다.
    func downloadCandidate(for song: SubsonicSong) -> DownloadCandidate {
        DownloadCandidate(
            url: url("download", ["id": song.id]),
            name: song.title,
            fileExtension: song.suffix,
            contentType: song.contentType,
            expectedBytes: song.size,
            sourceID: song.sourceID
        )
    }

    // MARK: - 요청

    private func get<Payload: SubsonicPayload>(_ endpoint: String, _ parameters: [String: String] = [:]) async throws -> Payload {
        let request = URLRequest(url: url(endpoint, parameters), timeoutInterval: Self.timeout)
        let (data, response) = try await URLSession.shared.data(for: request)

        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SubsonicError.http(status: http.statusCode)
        }
        guard let envelope = try? JSONDecoder().decode(SubsonicEnvelope<Payload>.self, from: data) else {
            // 오류 응답은 내용 필드가 없으므로 ping 형태로 한 번 더 읽어본다
            if let failure = try? JSONDecoder().decode(SubsonicEnvelope<PingPayload>.self, from: data),
               let error = failure.response.error {
                throw SubsonicError.server(code: error.code, message: error.message)
            }
            throw SubsonicError.notSubsonic
        }
        if envelope.response.status != "ok" {
            let error = envelope.response.error
            throw SubsonicError.server(code: error?.code ?? 0, message: error?.message)
        }
        return envelope.response
    }

    /// `{서버주소}/rest/{endpoint}?u=&t=&s=&v=&c=&f=json&...` (API 키 방식은 `apiKey=&v=&c=&f=json&...`)
    func url(_ endpoint: String, _ parameters: [String: String] = [:], salt: String = SubsonicClient.makeSalt()) -> URL {
        var components = URLComponents(
            url: server.url.appending(path: "rest").appending(path: endpoint),
            resolvingAgainstBaseURL: false
        )!
        components.queryItems = authQueryItems(salt: salt) + [
            URLQueryItem(name: "v", value: Self.apiVersion),
            URLQueryItem(name: "c", value: Self.clientName),
            URLQueryItem(name: "f", value: "json"),
        ] + parameters.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        return components.url!
    }

    private func authQueryItems(salt: String) -> [URLQueryItem] {
        switch server.auth {
        case .apiKey:
            return [URLQueryItem(name: "apiKey", value: secret)]
        case .password:
            let token = Insecure.MD5.hash(data: Data((secret + salt).utf8))
                .map { String(format: "%02x", $0) }
                .joined()
            return [
                URLQueryItem(name: "u", value: server.username),
                URLQueryItem(name: "t", value: token),
                URLQueryItem(name: "s", value: salt),
            ]
        }
    }

    static func makeSalt() -> String {
        (0..<12).map { _ in String(format: "%x", Int.random(in: 0..<16)) }.joined()
    }
}
