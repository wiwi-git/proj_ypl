//
//  MiniPlayerView.swift
//  PlojectYPL
//

import SwiftUI

/// 화면 하단에 떠 있는 유리 캡슐 재생바. 탭하면 전체 플레이어를 연다.
/// 왼쪽 디스크 둘레의 링이 재생 위치를 보여준다.
struct MiniPlayerView: View {
    @Environment(MusicPlayer.self) private var player
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            SpinningDiscView(image: player.currentTrack?.artwork, isSpinning: player.isPlaying)
                .frame(width: 40, height: 40)
                .padding(4)
                .overlay { progressRing }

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
                    .font(.title3)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(player.isPlaying ? "일시정지" : "재생")

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.body)
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("다음 곡")
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .padding(.vertical, 6)
        .glassBackground(in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        .contentShape(Capsule())
        .onTapGesture(perform: onTap)
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    private var progressRing: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: player.progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}
