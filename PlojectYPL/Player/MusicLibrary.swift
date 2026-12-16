//
//  MusicLibrary.swift
//  PlojectYPL
//

import AVFoundation
import UIKit

/// 앱의 `Documents` 폴더(파일 앱에서 보이는 "YPL" 폴더)를 다루는 곳.
/// 재생 목록을 읽어오는 것과 다운로드한 파일을 저장하는 것 모두 여기를 거친다.
enum MusicLibrary {
    /// 라이브러리에 보이는 파일 형식. AVAudioPlayer가 재생할 수 있는 것만 넣는다.
    /// (opus/webm은 iOS 기본 플레이어가 못 읽으므로 서버에서 mp3/m4a로 변환해야 한다)
    static let supportedExtensions: Set<String> = ["mp3", "m4a", "aac", "wav", "aif", "aiff"]

    static var directory: URL { URL.documentsDirectory }

    /// 예전 버전이 쓰던 `Documents/ypl_music`. 남아 있으면 `migrateLegacyFolder()`가 파일을 꺼낸다.
    private static var legacyDirectory: URL {
        URL.documentsDirectory.appending(path: "ypl_music", directoryHint: .isDirectory)
    }

    /// 폴더의 음악 파일을 읽어 제목순으로 정렬해 돌려준다.
    /// 파일에 태그(제목/아티스트/앨범아트)가 있으면 그 값을, 없으면 파일 이름을 쓴다.
    static func loadTracks() async -> [Track] {
        migrateLegacyFolder()

        let urls = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )) ?? []

        let tracks = await withTaskGroup(of: Track.self) { group in
            for url in urls where supportedExtensions.contains(url.pathExtension.lowercased()) {
                group.addTask { await makeTrack(from: url) }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }

        return tracks.sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// 내려받은 임시 파일을 라이브러리 폴더로 옮긴다. 같은 이름이 있으면 " (2)" 같은 번호를 붙인다.
    /// - Parameters:
    ///   - name: 확장자 없는 파일 이름. 쓸 수 없는 문자는 `_`로 바뀐다.
    ///   - fileExtension: `supportedExtensions` 중 하나
    @discardableResult
    static func importFile(at source: URL, name: String, fileExtension: String) throws -> URL {
        let destination = uniqueDestination(baseName: sanitizedFileName(name), extension: fileExtension.lowercased())
        try FileManager.default.moveItem(at: source, to: destination)
        return destination
    }

    // MARK: - Private

    /// `ypl_music` 안의 파일을 한 단계 위(`Documents`)로 옮기고, 비면 폴더를 지운다.
    /// 이름이 겹치면 " (2)"를 붙여서 옮기므로 덮어쓰지 않는다.
    private static func migrateLegacyFolder() {
        let fileManager = FileManager.default
        guard let files = try? fileManager.contentsOfDirectory(
            at: legacyDirectory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        ) else { return }

        for file in files {
            let destination = uniqueDestination(
                baseName: file.deletingPathExtension().lastPathComponent,
                extension: file.pathExtension
            )
            do {
                try fileManager.moveItem(at: file, to: destination)
            } catch {
                print("ypl_music 파일 이동 실패: \(file.lastPathComponent) - \(error)")
            }
        }

        let remaining = (try? fileManager.contentsOfDirectory(
            at: legacyDirectory,
            includingPropertiesForKeys: nil,
            options: .skipsHiddenFiles
        )) ?? []
        if remaining.isEmpty {
            try? fileManager.removeItem(at: legacyDirectory)
        }
    }

    /// `directory` 안에서 겹치지 않는 파일 경로. "제목.mp3"가 있으면 "제목 (2).mp3", "제목 (3).mp3" …
    private static func uniqueDestination(baseName: String, extension ext: String) -> URL {
        let suffix = ext.isEmpty ? "" : ".\(ext)"
        // 확장자만 다른 같은 이름(sample.m4a, sample.wav)도 목록에선 똑같이 보이므로 겹침으로 친다
        func isTaken(_ name: String) -> Bool {
            supportedExtensions.union([ext]).contains { other in
                let path = directory.appending(path: other.isEmpty ? name : "\(name).\(other)")
                return FileManager.default.fileExists(atPath: path.path(percentEncoded: false))
            }
        }
        var name = baseName
        var counter = 2
        while isTaken(name) {
            name = "\(baseName) (\(counter))"
            counter += 1
        }
        return directory.appending(path: name + suffix)
    }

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
