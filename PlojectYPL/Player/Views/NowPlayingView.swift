//
//  NowPlayingView.swift
//  PlojectYPL
//
//  Created by 위대연 on 3/24/25.
//

import SwiftUI

/// 전체 화면 플레이어 (시트).
/// 도는 원형 디스크 + 가운데 정렬 곡 정보 + 유리 캡슐 컨트롤 패널.
struct NowPlayingView: View {
    @Environment(MusicPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    /// 슬라이더를 드래그하는 동안의 값. 놓을 때 seek 한다.
    /// 드래그 중이 아닐 때는 항상 nil이어야 한다. (Slider는 곡이 바뀌어 범위가 줄면
    /// 스스로 값을 다시 써 넣는데, 그 값이 여기 남으면 진행 막대가 멈춘 것처럼 보인다)
    @State private var scrubTime: TimeInterval?

    private var track: Track? { player.currentTrack }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            SpinningDiscView(
                image: track?.artwork,
                isSpinning: player.isPlaying,
                showsGrooves: true,
                label: track.map { DiscLabel(title: $0.title, artist: $0.artist) }
            )
                .shadow(color: .black.opacity(0.3), radius: 30, y: 16)
                .frame(maxWidth: 300)
                .overlay { TonearmView(isOnRecord: player.isPlaying) }
                .padding(.horizontal, 16)

            Spacer(minLength: 28)

            trackInfo
                .padding(.bottom, 24)

            progressSection
                .padding(.bottom, 28)

            controlPanel

            Spacer(minLength: 24)
        }
        .padding(.horizontal, 24)
        .background { background }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Sections

    private var trackInfo: some View {
        VStack(spacing: 6) {
            Text(track?.title ?? "재생 중인 곡 없음")
                .font(.title3.weight(.bold))
                .lineLimit(2)
            Text(track?.artist.isEmpty == false ? track!.artist : "알 수 없는 아티스트")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var progressSection: some View {
        let duration = player.duration
        let time = min(scrubTime ?? player.currentTime, duration)
        return VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { time },
                    set: { newValue in
                        // 드래그 중일 때만 받는다. 범위 변경으로 생긴 자동 쓰기는 무시.
                        if scrubTime != nil { scrubTime = newValue }
                    }
                ),
                in: 0...max(duration, 0.1)
            ) { isEditing in
                if isEditing {
                    scrubTime = time
                } else if let scrubTime {
                    player.seek(to: scrubTime)
                    self.scrubTime = nil
                }
            }
            .onChange(of: track?.id) { scrubTime = nil }

            HStack {
                Text(time.minuteSecond)
                Spacer()
                Text(player.duration.minuteSecond)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    /// 반복 · 이전 · 재생 · 다음 · 닫기를 담은 유리 캡슐
    private var controlPanel: some View {
        HStack(spacing: 0) {
            Button {
                player.cyclePlayMode()
                ToastManager.shared.show(player.playMode.title, duration: 1.2)
            } label: {
                Image(systemName: player.playMode.symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(player.playMode == .normal ? Color.secondary : Color.accentColor)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .accessibilityLabel(player.playMode.title)

            Button {
                player.playPrevious()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.title2)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .accessibilityLabel("이전 곡")

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.white)
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 68, height: 68)
                    .background(Color.accentColor, in: Circle())
                    .shadow(color: Color.accentColor.opacity(0.45), radius: 12, y: 4)
            }
            .accessibilityLabel(player.isPlaying ? "일시정지" : "재생")

            Button {
                player.playNext()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.title2)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .accessibilityLabel("다음 곡")

            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .accessibilityLabel("닫기")
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .glassBackground(in: Capsule())
        .disabled(track == nil)
    }

    /// 디스크 뒤에 앨범아트 색이 은은하게 번지는 후광.
    /// 곡이 바뀌면 id가 바뀌어 이전 후광은 흐려지며 사라지고 새 후광이 나타난다 (크로스페이드).
    private var background: some View {
        ZStack {
            Color(.systemBackground)
            Group {
                if let artwork = track?.artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.accentColor
                }
            }
            .frame(width: 440, height: 440)
            .clipShape(Circle())
            .blur(radius: 90)
            .opacity(0.6)
            .offset(y: -140)
            .id(track?.id)
            .transition(.opacity)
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
