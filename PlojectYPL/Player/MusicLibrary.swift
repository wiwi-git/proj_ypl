//
//  MusicLibrary.swift
//  PlojectYPL
//

import AVFoundation
import UIKit

/// `Documents/ypl_music` 폴더를 다루는 곳.
/// 재생 목록을 읽어오는 것과 다운로드한 파일을 저장하는 것 모두 여기를 거친다.
enum MusicLibrary {
    static let fileExtension = "mp3"

    static var directory: URL {
        let url = URL.documentsDirectory.appending(path: "ypl_music", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// 폴더의 mp3 파일을 읽어 제목순으로 정렬해 돌려준다.
    /// 파일에 태그(제목/아티스트/앨범아트)가 있으면 그 값을, 없으면 파일 이름을 쓴다.
    static func loadTracks() async -> [Track] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )) ?? []

        let tracks = await withTaskGroup(of: Track.self) { group in
            for url in urls where url.pathExtension.lowercased() == fileExtension {
                group.addTask { await makeTrack(from: url) }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }

        return tracks.sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// 내려받은 임시 파일을 라이브러리 폴더로 옮긴다. 같은 이름이 있으면 " (2)" 같은 번호를 붙인다.
    @discardableResult
    static func importFile(at source: URL, title: String) throws -> URL {
        let baseName = sanitizedFileName(title)
        var destination = directory.appending(path: "\(baseName).\(fileExtension)")
        var counter = 2
        while FileManager.default.fileExists(atPath: destination.path(percentEncoded: false)) {
            destination = directory.appending(path: "\(baseName) (\(counter)).\(fileExtension)")
            counter += 1
        }
        try FileManager.default.moveItem(at: source, to: destination)
        return destination
    }

    // MARK: - Private

    private static func makeTrack(from url: URL) async -> Track {
        let fileName = url.deletingPathExtension().lastPathComponent
        let metadata = (try? await AVURLAsset(url: url).load(.commonMetadata)) ?? []

        let title = await stringValue(.commonIdentifierTitle, in: metadata)
        let artist = await stringValue(.commonIdentifierArtist, in: metadata)
        let artworkData = await AVMetadataItem
            .metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierArtwork)
            .first?
            .loadDataValue()

        return Track(
            url: url,
            title: title?.nilIfBlank ?? fileName,
            artist: artist ?? "",
            artwork: artworkData.flatMap(UIImage.init(data:))
        )
    }

    private static func stringValue(_ identifier: AVMetadataIdentifier, in items: [AVMetadataItem]) async -> String? {
        guard let item = AVMetadataItem.metadataItems(from: items, filteredByIdentifier: identifier).first else {
            return nil
        }
        return try? await item.load(.stringValue)
    }

    /// 파일 이름에 쓸 수 없는 문자를 `_`로 바꾼다. (외부 제목에 `/`가 있으면 저장이 실패했었음)
    private static func sanitizedFileName(_ title: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.controlCharacters)
        let cleaned = title
            .components(separatedBy: invalid)
            .joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            return "audio-\(Int(Date().timeIntervalSince1970))"
        }
        return String(cleaned.prefix(150))
    }
}

private extension AVMetadataItem {
    func loadDataValue() async -> Data? {
        try? await load(.dataValue)
    }
}

private extension String {
    var nilIfBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}
