//
//  SubsonicModels.swift
//  Pandol
//
//  Subsonic API(JSON) 응답 모델. Navidrome · Gonic · Airsonic · Ampache · Nextcloud Music 공통.
//  서버마다 id가 문자열/숫자로 다르게 오므로 `flexibleString`으로 받는다.
//

import Foundation

/// 서버에 로그인하는 방식
enum SubsonicAuthMethod: String, Codable, CaseIterable {
    /// 아이디 + 비밀번호. 서버로는 `t = md5(비밀번호 + salt)` 토큰을 보낸다
    case password
    /// OpenSubsonic API 키 (`apiKey`). Navidrome은 웹 화면의 "Players & API keys"에서 만든다
    case apiKey
}

/// 등록한 서버 (비밀번호·API 키는 Keychain에 따로 저장)
struct SubsonicServer: Codable, Equatable {
    var url: URL
    /// API 키 방식이면 비어 있을 수 있다 (키가 곧 계정)
    var username: String
    var auth: SubsonicAuthMethod = .password

    var displayName: String { url.host() ?? url.absoluteString }

    /// "아이디 · 서버" (API 키 방식이고 아이디가 없으면 "API 키 · 서버")
    var accountLabel: String {
        let who = username.isEmpty ? (auth == .apiKey ? "API 키" : "") : username
        return who.isEmpty ? displayName : "\(who) · \(displayName)"
    }

    init(url: URL, username: String, auth: SubsonicAuthMethod = .password) {
        self.url = url
        self.username = username
        self.auth = auth
    }

    /// 인증 방식이 없던 예전 저장값은 비밀번호 방식으로 읽는다
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        url = try container.decode(URL.self, forKey: .url)
        username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        auth = try container.decodeIfPresent(SubsonicAuthMethod.self, forKey: .auth) ?? .password
    }
}

struct SubsonicArtist: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let albumCount: Int?
    let coverArt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.flexibleString(.id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "알 수 없는 아티스트"
        albumCount = try c.decodeIfPresent(Int.self, forKey: .albumCount)
        coverArt = try? c.flexibleString(.coverArt)
    }

    private enum CodingKeys: String, CodingKey { case id, name, albumCount, coverArt }
}

struct SubsonicAlbum: Identifiable, Hashable, Decodable {
    let id: String
    let name: String
    let artist: String?
    let songCount: Int?
    let year: Int?
    let coverArt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.flexibleString(.id)
        // ID3 방식은 name, 폴더 방식(옛 서버)은 title
        name = try c.decodeIfPresent(String.self, forKey: .name)
            ?? c.decodeIfPresent(String.self, forKey: .title)
            ?? "제목 없는 앨범"
        artist = try c.decodeIfPresent(String.self, forKey: .artist)
        songCount = try c.decodeIfPresent(Int.self, forKey: .songCount)
        year = try c.decodeIfPresent(Int.self, forKey: .year)
        coverArt = try? c.flexibleString(.coverArt)
    }

    private enum CodingKeys: String, CodingKey { case id, name, title, artist, songCount, year, coverArt }
}

struct SubsonicSong: Identifiable, Hashable, Decodable {
    let id: String
    let title: String
    let artist: String?
    let album: String?
    let track: Int?
    let duration: Int?
    let size: Int64?
    /// 원본 파일 확장자 (mp3, m4a, flac …)
    let suffix: String?
    let contentType: String?
    let coverArt: String?

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.flexibleString(.id)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "제목 없음"
        artist = try c.decodeIfPresent(String.self, forKey: .artist)
        album = try c.decodeIfPresent(String.self, forKey: .album)
        track = try c.decodeIfPresent(Int.self, forKey: .track)
        duration = try c.decodeIfPresent(Int.self, forKey: .duration)
        size = try c.decodeIfPresent(Int64.self, forKey: .size)
        suffix = try c.decodeIfPresent(String.self, forKey: .suffix)?.lowercased()
        contentType = try c.decodeIfPresent(String.self, forKey: .contentType)
        coverArt = try? c.flexibleString(.coverArt)
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, artist, album, track, duration, size, suffix, contentType, coverArt
    }

    /// iOS가 재생할 수 있는 원본 형식인지 (flac/opus/ogg 등은 받지 않는다)
    var isNativelyPlayable: Bool {
        suffix.map(MusicLibrary.supportedExtensions.contains) ?? false
    }

    /// 다운로드 목록에서 이 곡을 찾기 위한 키
    var sourceID: String { "subsonic:\(id)" }
}

struct SubsonicSearchResult {
    var artists: [SubsonicArtist] = []
    var albums: [SubsonicAlbum] = []
    var songs: [SubsonicSong] = []

    var isEmpty: Bool { artists.isEmpty && albums.isEmpty && songs.isEmpty }
}

// MARK: - 응답 봉투

/// `{"subsonic-response": {"status": "ok", "version": "1.16.1", ...내용}}`
struct SubsonicEnvelope<Payload: SubsonicPayload>: Decodable {
    let response: Payload

    private enum CodingKeys: String, CodingKey {
        case response = "subsonic-response"
    }
}

protocol SubsonicPayload: Decodable {
    var status: String { get }
    var error: SubsonicServerError? { get }
}

struct SubsonicServerError: Decodable {
    let code: Int
    let message: String?
}

struct PingPayload: SubsonicPayload {
    let status: String
    let error: SubsonicServerError?
}

struct ArtistsPayload: SubsonicPayload {
    struct Index: Decodable { let artist: [SubsonicArtist]? }
    struct Artists: Decodable { let index: [Index]? }

    let status: String
    let error: SubsonicServerError?
    let artists: Artists?
}

struct ArtistPayload: SubsonicPayload {
    struct Artist: Decodable { let album: [SubsonicAlbum]? }

    let status: String
    let error: SubsonicServerError?
    let artist: Artist?
}

struct AlbumPayload: SubsonicPayload {
    struct Album: Decodable { let song: [SubsonicSong]? }

    let status: String
    let error: SubsonicServerError?
    let album: Album?
}

struct SearchPayload: SubsonicPayload {
    struct Result: Decodable {
        let artist: [SubsonicArtist]?
        let album: [SubsonicAlbum]?
        let song: [SubsonicSong]?
    }

    let status: String
    let error: SubsonicServerError?
    let searchResult3: Result?
}

extension KeyedDecodingContainer {
    /// 문자열이든 숫자든 문자열로 받는다
    func flexibleString(_ key: Key) throws -> String {
        if let string = try? decode(String.self, forKey: key) { return string }
        if let number = try? decode(Int64.self, forKey: key) { return String(number) }
        throw DecodingError.keyNotFound(key, .init(codingPath: codingPath, debugDescription: "id 없음"))
    }
}
