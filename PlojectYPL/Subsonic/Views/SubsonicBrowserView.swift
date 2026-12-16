//
//  SubsonicBrowserView.swift
//  PlojectYPL
//
//  음악 서버 탐색: 아티스트 목록(+검색) → 아티스트의 앨범 → 앨범의 곡 → 받기
//

import SwiftUI

/// 불러오기 상태 (탐색 화면들 공통)
private enum Loadable<Value> {
    case loading
    case loaded(Value)
    case failed(String)
}

// MARK: - 아티스트 목록 + 검색

struct SubsonicBrowserView: View {
    @Environment(SubsonicAccount.self) private var account

    @State private var artists: Loadable<[SubsonicArtist]> = .loading
    @State private var query = ""
    @State private var searchResult: SubsonicSearchResult?

    var body: some View {
        Group {
            if let client = account.client {
                content(client)
            } else {
                ContentUnavailableView {
                    Label("음악 서버가 없습니다", systemImage: "server.rack")
                } description: {
                    Text("Navidrome 같은 Subsonic 호환 서버를 등록하면 그 안의 곡을 골라 받을 수 있어요.")
                } actions: {
                    NavigationLink("서버 등록", value: Route.subsonicSettings)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle(account.server?.displayName ?? "내 음악 서버")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if account.server != nil {
                NavigationLink(value: Route.subsonicSettings) {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("서버 설정")
            }
        }
    }

    @ViewBuilder
    private func content(_ client: SubsonicClient) -> some View {
        List {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                artistList(client)
            } else if let searchResult {
                SearchResultSections(result: searchResult, client: client)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        // iOS 26은 검색창을 화면 맨 아래에 띄우는데, 그 자리를 미니플레이어가 덮는다 → 위쪽에 고정
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "아티스트, 앨범, 곡 검색")
        .task(id: account.server) { await loadArtists(client) }
        .task(id: query) { await search(client) }
        .refreshable { await loadArtists(client) }
    }

    @ViewBuilder
    private func artistList(_ client: SubsonicClient) -> some View {
        switch artists {
        case .loading:
            ProgressView().frame(maxWidth: .infinity)
        case let .failed(message):
            ContentUnavailableView {
                Label("불러오지 못했습니다", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("다시 시도") { Task { await loadArtists(client) } }
            }
        case let .loaded(list) where list.isEmpty:
            ContentUnavailableView(
                "음악이 없습니다",
                systemImage: "music.note.list",
                description: Text("서버가 음악 폴더를 처음 읽는 중이면 목록이 비어 있을 수 있어요. 잠시 후 아래로 당겨 새로고침해 주세요.")
            )
        case let .loaded(list):
            ForEach(list) { artist in
                NavigationLink(value: Route.subsonicArtist(artist)) {
                    ArtistRow(artist: artist, client: client)
                }
            }
        }
    }

    private func loadArtists(_ client: SubsonicClient) async {
        if case .loaded = artists {} else { artists = .loading }
        do {
            artists = .loaded(try await client.artists())
        } catch is CancellationError {
        } catch {
            artists = .failed(DownloadError.message(for: error))
        }
    }

    private func search(_ client: SubsonicClient) async {
        let text = query.trimmingCharacters(in: .whitespaces)
        searchResult = nil
        guard !text.isEmpty else { return }
        // 입력이 멈출 때까지 잠깐 기다린다 (느린 서버에 요청이 몰리지 않게)
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        do {
            searchResult = try await client.search(text)
        } catch {
            if !Task.isCancelled {
                searchResult = SubsonicSearchResult()
                ToastManager.shared.show(DownloadError.message(for: error))
            }
        }
    }
}

private struct SearchResultSections: View {
    let result: SubsonicSearchResult
    let client: SubsonicClient

    var body: some View {
        if result.isEmpty {
            ContentUnavailableView.search
        }
        if !result.artists.isEmpty {
            Section("아티스트") {
                ForEach(result.artists) { artist in
                    NavigationLink(value: Route.subsonicArtist(artist)) {
                        ArtistRow(artist: artist, client: client)
                    }
                }
            }
        }
        if !result.albums.isEmpty {
            Section("앨범") {
                ForEach(result.albums) { album in
                    NavigationLink(value: Route.subsonicAlbum(album)) {
                        AlbumRow(album: album, client: client)
                    }
                }
            }
        }
        if !result.songs.isEmpty {
            Section("곡") {
                ForEach(result.songs) { song in
                    SongRow(song: song, client: client, showsAlbum: true)
                }
            }
        }
    }
}

// MARK: - 아티스트 → 앨범

struct SubsonicArtistView: View {
    @Environment(SubsonicAccount.self) private var account
    let artist: SubsonicArtist

    @State private var albums: Loadable<[SubsonicAlbum]> = .loading

    var body: some View {
        List {
            if let client = account.client {
                switch albums {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity)
                case let .failed(message):
                    Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                case let .loaded(list):
                    ForEach(list) { album in
                        NavigationLink(value: Route.subsonicAlbum(album)) {
                            AlbumRow(album: album, client: client)
                        }
                    }
                }
            }
        }
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let client = account.client else { return }
            do {
                albums = .loaded(try await client.albums(ofArtist: artist.id))
            } catch {
                albums = .failed(DownloadError.message(for: error))
            }
        }
    }
}

// MARK: - 앨범 → 곡

struct SubsonicAlbumView: View {
    @Environment(SubsonicAccount.self) private var account
    @Environment(DownloadManager.self) private var downloads
    @Environment(MusicPlayer.self) private var player
    let album: SubsonicAlbum

    @State private var songs: Loadable<[SubsonicSong]> = .loading

    var body: some View {
        List {
            if let client = account.client {
                Section {
                    header(client)
                }
                .listRowBackground(Color.clear)

                switch songs {
                case .loading:
                    ProgressView().frame(maxWidth: .infinity)
                case let .failed(message):
                    Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                case let .loaded(list):
                    Section {
                        ForEach(list) { song in
                            SongRow(song: song, client: client, showsAlbum: false)
                        }
                    }
                }
            }
        }
        .navigationTitle(album.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard let client = account.client else { return }
            do {
                songs = .loaded(try await client.songs(inAlbum: album.id))
            } catch {
                songs = .failed(DownloadError.message(for: error))
            }
        }
    }

    private func header(_ client: SubsonicClient) -> some View {
        VStack(spacing: 12) {
            CoverArt(id: album.coverArt, client: client, size: 600)
                .frame(width: 200, height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 6)

            VStack(spacing: 4) {
                Text(album.name).font(.title3.weight(.bold)).multilineTextAlignment(.center)
                Text([album.artist, album.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if case let .loaded(list) = songs {
                let states = list.map { ($0, SongDownloadState(song: $0, downloads: downloads, player: player)) }
                let pending = states.filter { $0.1 == .available }.map(\.0)
                let isDownloading = states.contains { if case .downloading = $0.1 { true } else { false } }
                let title = !pending.isEmpty ? "전체 받기 (\(pending.count)곡)" : isDownloading ? "받는 중…" : "모두 받음"
                Button {
                    pending.forEach { downloads.enqueue(client.downloadCandidate(for: $0)) }
                    ToastManager.shared.show("\(pending.count)곡 받기 시작")
                } label: {
                    Label(title, systemImage: "arrow.down.circle.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .disabled(pending.isEmpty)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - 행

private struct ArtistRow: View {
    let artist: SubsonicArtist
    let client: SubsonicClient

    var body: some View {
        HStack(spacing: 12) {
            CoverArt(id: artist.coverArt, client: client, size: 120)
                .frame(width: 44, height: 44)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(artist.name).lineLimit(1)
                if let count = artist.albumCount {
                    Text("앨범 \(count)개").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct AlbumRow: View {
    let album: SubsonicAlbum
    let client: SubsonicClient

    var body: some View {
        HStack(spacing: 12) {
            CoverArt(id: album.coverArt, client: client, size: 120)
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(album.name).lineLimit(1)
                Text([album.artist, album.year.map(String.init), album.songCount.map { "\($0)곡" }]
                    .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// 곡 한 줄 + 오른쪽에 상태별 버튼 (받기 / 진행률 / 받음 / 재생 불가)
private struct SongRow: View {
    @Environment(DownloadManager.self) private var downloads
    @Environment(MusicPlayer.self) private var player
    let song: SubsonicSong
    let client: SubsonicClient
    let showsAlbum: Bool

    var body: some View {
        let state = SongDownloadState(song: song, downloads: downloads, player: player)
        HStack(spacing: 12) {
            if showsAlbum {
                CoverArt(id: song.coverArt, client: client, size: 120)
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Text(song.track.map(String.init) ?? "–")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(width: 24)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title).lineLimit(1)
                Text(subtitle(state))
                    .font(.caption)
                    .foregroundStyle(state == .unsupported ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)
            trailing(state)
        }
    }

    private func subtitle(_ state: SongDownloadState) -> String {
        if state == .unsupported {
            return "\(song.suffix?.uppercased() ?? "이 형식")은 iPhone에서 재생할 수 없어요"
        }
        var parts: [String] = []
        if showsAlbum, let album = song.album { parts.append(album) } else if let artist = song.artist { parts.append(artist) }
        if let duration = song.duration { parts.append(TimeInterval(duration).minuteSecond) }
        if let suffix = song.suffix { parts.append(suffix.uppercased()) }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func trailing(_ state: SongDownloadState) -> some View {
        switch state {
        case .available:
            Button {
                downloads.enqueue(client.downloadCandidate(for: song))
            } label: {
                Image(systemName: "arrow.down.circle").font(.title2)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("받기")
        case let .downloading(progress):
            ZStack {
                Circle().stroke(Color.primary.opacity(0.12), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress ?? 0.05)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 22, height: 22)
            .accessibilityLabel("받는 중")
        case .downloaded:
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .accessibilityLabel("받음")
        case .failed:
            Button {
                downloads.enqueue(client.downloadCandidate(for: song))
            } label: {
                Image(systemName: "exclamationmark.arrow.circlepath").font(.title2).foregroundStyle(.orange)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("다시 받기")
        case .unsupported:
            Image(systemName: "nosign").foregroundStyle(.secondary)
        }
    }
}

/// 서버의 곡이 이 기기에서 어떤 상태인지
private enum SongDownloadState: Equatable {
    case available
    case downloading(Double?)
    case downloaded
    case failed
    case unsupported

    @MainActor
    init(song: SubsonicSong, downloads: DownloadManager, player: MusicPlayer) {
        if let item = downloads.item(sourceID: song.sourceID) {
            switch item.state {
            case let .downloading(progress): self = .downloading(progress); return
            case .importing: self = .downloading(1); return
            case .completed: self = .downloaded; return
            case .failed: self = .failed; return
            }
        }
        if !song.isNativelyPlayable {
            self = .unsupported
        } else if player.tracks.contains(where: { $0.title == song.title && $0.artist == (song.artist ?? "") }) {
            // 라이브러리에 제목·아티스트가 같은 곡이 있으면 이미 받은 것으로 본다
            self = .downloaded
        } else {
            self = .available
        }
    }
}

/// 서버의 앨범아트. 없으면 음표 아이콘.
private struct CoverArt: View {
    let id: String?
    let client: SubsonicClient
    let size: Int

    var body: some View {
        AsyncImage(url: id.map { client.coverArtURL($0, size: size) }) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color.accentColor, Color(red: 0.10, green: 0.32, blue: 0.86)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay {
                    Image(systemName: "music.note").foregroundStyle(.white.opacity(0.8))
                }
            }
        }
    }
}
