//
//  MainScreen.swift
//  PlojectYPL
//
//  Created by 위대연 on 11/28/24.
//

import SwiftUI

enum Route: Hashable {
    case download
    case linkDownload
    case subsonic
    case subsonicSettings
    case subsonicArtist(SubsonicArtist)
    case subsonicAlbum(SubsonicAlbum)
}

/// 라이브러리(네비게이션) + 하단 미니플레이어 + 전체 플레이어 시트
struct MainScreen: View {
    @State private var player = MusicPlayer()
    @State private var downloads = DownloadManager.shared
    @State private var subsonic = SubsonicAccount.shared
    @State private var isNowPlayingPresented = false

    var body: some View {
        NavigationStack {
            LibraryView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .download: DownloadHomeView()
                    case .linkDownload: LinkDownloadView()
                    case .subsonic: SubsonicBrowserView()
                    case .subsonicSettings: SubsonicSettingsView()
                    case let .subsonicArtist(artist): SubsonicArtistView(artist: artist)
                    case let .subsonicAlbum(album): SubsonicAlbumView(album: album)
                    }
                }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if player.currentTrack != nil {
                MiniPlayerView { isNowPlayingPresented = true }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: player.currentTrack != nil)
        .sheet(isPresented: $isNowPlayingPresented) {
            NowPlayingView()
                .environment(player)
        }
        // 다운로드가 라이브러리에 들어오면 목록을 다시 읽는다 (백그라운드에서 끝난 것 포함)
        .onChange(of: downloads.libraryRevision) {
            Task { await player.reloadLibrary() }
        }
        .environment(player)
        .environment(downloads)
        .environment(subsonic)
        .toast()
    }
}

#Preview {
    MainScreen()
}
