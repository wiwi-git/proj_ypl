//
//  LibraryView.swift
//  PlojectYPL
//
//  Created by 위대연 on 3/24/25.
//

import SwiftUI

/// 곡 목록. 화면에 들어올 때와 당겨서 새로고침할 때 폴더를 다시 읽는다.
struct LibraryView: View {
    @Environment(MusicPlayer.self) private var player
    @State private var editingTrack: Track?
    @State private var deletingTrack: Track?

    var body: some View {
        List {
            ForEach(Array(player.tracks.enumerated()), id: \.element.id) { index, track in
                Button {
                    player.play(at: index)
                } label: {
                    TrackRow(
                        track: track,
                        isCurrent: player.currentIndex == index,
                        isPlaying: player.isPlaying
                    )
                }
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                .swipeActions(edge: .trailing) {
                    // role: .destructive를 주면 확인 전에 줄부터 사라졌다가, 확인 후 다시 나타났다 사라진다.
                    // 확인 창을 거치므로 일반 버튼에 빨간색만 입힌다.
                    Button("삭제", systemImage: "trash") { deletingTrack = track }
                        .tint(.red)
                    Button("정보 수정", systemImage: "pencil") { editingTrack = track }
                        .tint(.orange)
                }
                .contextMenu {
                    Button("정보 수정", systemImage: "pencil") { editingTrack = track }
                    Button("삭제", systemImage: "trash", role: .destructive) { deletingTrack = track }
                }
            }
        }
        .sheet(item: $editingTrack) { track in
            TrackEditView(track: track)
        }
        .confirmationDialog(
            "이 레코드를 삭제할까요?",
            isPresented: Binding(get: { deletingTrack != nil }, set: { if !$0 { deletingTrack = nil } }),
            titleVisibility: .visible,
            presenting: deletingTrack
        ) { track in
            Button("삭제", role: .destructive) {
                Task { await player.deleteTrack(track) }
            }
        } message: { track in
            Text("“\(track.title)” 파일이 휴대폰에서 지워지며 되돌릴 수 없습니다.")
        }
        .listStyle(.plain)
        .animation(.default, value: player.tracks.map(\.id))  // 삭제된 줄이 부드럽게 빠지도록
        .overlay {
            if player.tracks.isEmpty {
                ContentUnavailableView {
                    Label("음악이 없어요", systemImage: "music.note.list")
                } description: {
                    Text("오른쪽 위 다운로드 버튼으로 음악을 추가하거나\n파일 앱에서 mp3를 넣은 뒤 당겨서 새로고침하세요.")
                }
            }
        }
        .navigationTitle("내 레코드")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.download) {
                    Image(systemName: "arrow.down.circle")
                }
                .accessibilityLabel("음악 다운로드")
            }
        }
        .refreshable { await player.reloadLibrary() }
        .task { await player.reloadLibrary() }
    }
}

private struct TrackRow: View {
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(image: track.artwork)
                .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.body.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Color.accentColor : Color.primary)
                    .lineLimit(1)
                if !track.artist.isEmpty {
                    Text(track.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            if isCurrent {
                Image(systemName: "waveform")
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                    .foregroundStyle(Color.accentColor)
            }
        }
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack {
        LibraryView()
    }
    .environment(MusicPlayer())
}
