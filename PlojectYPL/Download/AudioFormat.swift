//
//  AudioFormat.swift
//  PlojectYPL
//

import Foundation

/// 파일 이름 · MIME 타입 · 파일 앞부분 바이트로 음악 형식(확장자)을 알아낸다.
/// AVFoundation은 확장자를 보고 형식을 고르므로, 받은 파일엔 꼭 맞는 확장자를 붙여야 한다.
enum AudioFormat {
    static func fileExtension(forName name: String) -> String? {
        let ext = (name as NSString).pathExtension.lowercased()
        return MusicLibrary.supportedExtensions.contains(ext) ? ext : nil
    }

    static func fileExtension(forMIMEType mimeType: String) -> String? {
        switch mimeType {
        case "audio/mpeg", "audio/mp3", "audio/mpeg3", "audio/x-mpeg-3": "mp3"
        case "audio/mp4", "audio/m4a", "audio/x-m4a", "audio/aacp": "m4a"
        case "audio/aac", "audio/x-aac": "aac"
        case "audio/wav", "audio/x-wav", "audio/wave", "audio/vnd.wave": "wav"
        case "audio/aiff", "audio/x-aiff": "aiff"
        default: nil
        }
    }

    /// 음악이지만 iPhone(AVAudioPlayer)이 재생하지 못하는 형식. 받기 전에 거른다.
    static let unsupportedExtensions: Set<String> = [
        "flac", "ogg", "oga", "opus", "webm", "weba", "wma", "ape", "mka", "wv", "dsf", "dff",
    ]

    static func isUnsupportedAudio(name: String) -> Bool {
        unsupportedExtensions.contains((name as NSString).pathExtension.lowercased())
    }

    static func isUnsupportedAudio(mimeType: String) -> Bool {
        [
            "audio/flac", "audio/x-flac", "audio/ogg", "audio/opus", "audio/webm", "video/webm",
            "audio/x-ms-wma", "audio/ape", "audio/x-ape", "audio/x-matroska", "audio/wavpack",
        ].contains(mimeType)
    }

    /// 확실히 음악이 아닌 응답 (웹페이지, JSON, 이미지 …)
    static func isClearlyNotAudio(mimeType: String) -> Bool {
        mimeType.hasPrefix("text/")
            || mimeType.hasPrefix("image/")
            || ["application/json", "application/xml", "application/xhtml+xml", "application/javascript"].contains(mimeType)
    }

    /// 확장자를 뺀 이름. 퍼센트 인코딩을 풀고, 비어 있으면 nil.
    static func baseName(of fileName: String) -> String? {
        let decoded = fileName.removingPercentEncoding ?? fileName
        let base = (decoded as NSString).deletingPathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        return base.isEmpty || base == "/" ? nil : base
    }

    enum Sniffed: Equatable {
        case audio(String)
        case html
        case unknown
    }

    /// 파일 앞부분을 읽어 형식을 판단한다. 서버가 알려준 이름/타입보다 믿을 만하다.
    static func sniff(fileAt url: URL) -> Sniffed {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return .unknown }
        defer { try? handle.close() }
        let data = (try? handle.read(upToCount: 16)) ?? Data()
        return sniff(Data(data))
    }

    static func sniff(_ data: Data) -> Sniffed {
        let bytes = [UInt8](data)
        guard bytes.count >= 4 else { return .unknown }

        func ascii(_ range: Range<Int>) -> String? {
            guard range.upperBound <= bytes.count else { return nil }
            return String(bytes: bytes[range], encoding: .ascii)
        }

        if ascii(0..<3) == "ID3" { return .audio("mp3") }
        if ascii(4..<8) == "ftyp" { return .audio("m4a") }
        if ascii(0..<4) == "RIFF", ascii(8..<12) == "WAVE" { return .audio("wav") }
        if ascii(0..<4) == "FORM", ["AIFF", "AIFC"].contains(ascii(8..<12)) { return .audio("aiff") }
        if bytes[0] == 0xFF {
            // ADTS(AAC): 1111 1111 1111 x00x  /  MPEG 오디오(mp3): 1111 1111 111x xLLx (L ≠ 00)
            if bytes[1] & 0xF6 == 0xF0 { return .audio("aac") }
            if bytes[1] & 0xE0 == 0xE0, bytes[1] & 0x06 != 0 { return .audio("mp3") }
        }

        let head = (String(bytes: bytes, encoding: .utf8) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if head.hasPrefix("<!doctype") || head.hasPrefix("<html") || head.hasPrefix("<?xml") || head.hasPrefix("{") {
            return .html
        }
        return .unknown
    }
}
