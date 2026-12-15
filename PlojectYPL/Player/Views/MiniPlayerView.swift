//
//  MiniPlayerView.swift
//  PlojectYPL
//

import SwiftUI

/// 화면 하단에 떠 있는 작은 재생바. 탭하면 전체 플레이어를 연다.
struct MiniPlayerView: View {
    @Environment(MusicPlayer.self) private var player
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(image: player.currentTrack?.artwork, cornerRadius: 8)
                .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 1) {
                Text(player.currentTrack?.title ?? "")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if let artist = player.currentTrack?.artist, !artist.isEmpty {
                    Text(artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(player.isPlaying ? "일시정지" : "재생")

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title3)
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("다음 곡")
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(alignment: .bottom) {
            progressLine
        }
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onTapGesture(perform: onTap)
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
    }

    private var progressLine: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(Color.accentColor)
                .frame(width: proxy.size.width * player.progress, height: 2)
        }
        .frame(height: 2)
        .padding(.horizontal, 18)
        .padding(.bottom, 1)
    }
}
