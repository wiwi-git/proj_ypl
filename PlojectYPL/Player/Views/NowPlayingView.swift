//
//  NowPlayingView.swift
//  PlojectYPL
//
//  Created by 위대연 on 3/24/25.
//

import SwiftUI

/// 전체 화면 플레이어 (시트)
struct NowPlayingView: View {
    @Environment(MusicPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    /// 슬라이더를 드래그하는 동안의 값. 놓을 때 seek 한다.
    @State private var scrubTime: TimeInterval?

    private var track: Track? { player.currentTrack }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 32)

            ArtworkView(image: track?.artwork, cornerRadius: 20)
                .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
                .scaleEffect(player.isPlaying ? 1 : 0.86)
                .animation(.spring(duration: 0.45, bounce: 0.3), value: player.isPlaying)
                .padding(.horizontal, 28)

            Spacer(minLength: 32)

            trackInfo
                .padding(.bottom, 20)

            progressSection
                .padding(.bottom, 28)

            transportControls
                .padding(.bottom, 32)

            playModeButton

            Spacer(minLength: 24)
        }
        .padding(.horizontal, 28)
        .background { background }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Sections

    private var trackInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(track?.title ?? "재생 중인 곡 없음")
                .font(.title3.weight(.bold))
                .lineLimit(2)
            Text(track?.artist.isEmpty == false ? track!.artist : "알 수 없는 아티스트")
                .font(.body)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var progressSection: some View {
        let time = scrubTime ?? player.currentTime
        return VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { min(time, player.duration) },
                    set: { scrubTime = $0 }
                ),
                in: 0...max(player.duration, 0.1)
            ) { isEditing in
                if !isEditing, let scrubTime {
                    player.seek(to: scrubTime)
                    self.scrubTime = nil
                }
            }

            HStack {
                Text(time.minuteSecond)
                Spacer()
                Text("-" + (player.duration - time).minuteSecond)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var transportControls: some View {
        HStack {
            Spacer()
            Button {
                player.playPrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30))
                    .frame(width: 64, height: 64)
            }
            .accessibilityLabel("이전 곡")

            Spacer()

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 48))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 80, height: 80)
            }
            .accessibilityLabel(player.isPlaying ? "일시정지" : "재생")

            Spacer()

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30))
                    .frame(width: 64, height: 64)
            }
            .accessibilityLabel("다음 곡")
            Spacer()
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .disabled(track == nil)
    }

    private var playModeButton: some View {
        let mode = player.playMode
        let isActive = mode != .normal
        return Button {
            player.cyclePlayMode()
        } label: {
            Label(mode.title, systemImage: mode.symbolName)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                .background(
                    (isActive ? Color.accentColor : Color.secondary).opacity(0.15),
                    in: Capsule()
                )
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.borderless)
    }

    /// 앨범아트를 크게 흐려서 배경으로 쓴다.
    /// 곡이 바뀌면 id가 바뀌어 이전 배경은 흐려지며 사라지고 새 배경이 나타난다 (크로스페이드).
    private var background: some View {
        ZStack {
            Color(.systemBackground)
            if let artwork = track?.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .blur(radius: 70)
                    .opacity(0.55)
                    .id(track?.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.8), value: track?.id)
        .ignoresSafeArea()
    }
}

#Preview {
    Color.clear.sheet(isPresented: .constant(true)) {
        NowPlayingView()
            .environment(MusicPlayer())
    }
}
