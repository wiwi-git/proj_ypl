//
//  MainScreen.swift
//  PlojectYPL
//
//  Created by 위대연 on 11/28/24.
//

import SwiftUI

enum Route: Hashable {
    case download
}

/// 라이브러리(네비게이션) + 하단 미니플레이어 + 전체 플레이어 시트
struct MainScreen: View {
    @State private var player = MusicPlayer()
    @State private var isNowPlayingPresented = false

    var body: some View {
        NavigationStack {
            LibraryView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .download: DownloadView()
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
        .environment(player)
        .toast()
    }
}

#Preview {
    MainScreen()
}
