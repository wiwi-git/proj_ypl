//
//  NowPlayingView.swift
//  Pandol
//
//  Created by 위대연 on 3/24/25.
//

import SwiftUI

/// 전체 화면 플레이어 (시트).
/// 도는 원형 디스크 + 가운데 정렬 곡 정보 + 유리 캡슐 컨트롤 패널.
/// 넓은 화면(펼친 iPhone Duo 등)에서는 디스크를 왼쪽, 곡 정보와 컨트롤을 오른쪽에 둔다.
struct NowPlayingView: View {
    @Environment(MusicPlayer.self) private var player
    @Environment(\.dismiss) private var dismiss

    /// 진행 막대를 드래그하는 동안의 값. 손을 떼면 seek 하고 nil로 돌아간다.
    @State private var scrubTime: TimeInterval?

    private var track: Track? { player.currentTrack }

    /// 가로로 충분히 넓고 정사각형에 가까우면 좌우 배치. 일반 iPhone(세로)과 접힌 Duo는 세로 배치.
    static func isWide(_ size: CGSize) -> Bool {
        size.width >= 640 && size.width >= size.height * 0.9
    }

    var body: some View {
        GeometryReader { proxy in
            let isWide = Self.isWide(proxy.size)
            Group {
                if isWide {
                    wideLayout(height: proxy.size.height)
                } else {
                    tallLayout
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background { background(isWide: isWide, width: proxy.size.width) }
        }
        .presentationDragIndicator(.visible)
    }

    // MARK: - Layouts

    private var tallLayout: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            disc
                .frame(maxWidth: 300)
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
    }

    private func wideLayout(height: CGFloat) -> some View {
        HStack(spacing: 48) {
            disc
                .frame(maxWidth: min(height * 0.62, 420))

            VStack(spacing: 0) {
                trackInfo
                    .padding(.bottom, 28)
                progressSection
                    .padding(.bottom, 32)
                controlPanel
            }
            .frame(maxWidth: 440)
        }
        .padding(.horizontal, 48)
    }

    // MARK: - Sections

    private var disc: some View {
        SpinningDiscView(
            image: track?.artwork,
            isSpinning: player.isPlaying,
            showsGrooves: true,
            label: track.map { DiscLabel(title: $0.title, artist: $0.artist) }
        )
            .shadow(color: .black.opacity(0.3), radius: 30, y: 16)
            .overlay { TonearmView(isOnRecord: player.isPlaying) }
    }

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
        return VStack(spacing: 6) {
            ProgressScrubber(
                time: time,
                duration: duration,
                isScrubbing: scrubTime != nil,
                onScrub: { scrubTime = $0 },
                onCommit: { target in
                    player.seek(to: target)
                    scrubTime = nil
                },
                onStep: { delta in
                    player.seek(to: min(max(player.currentTime + delta, 0), duration))
                }
            )
            .onChange(of: track?.id) { scrubTime = nil }

            HStack {
                Text(time.minuteSecond)
                Spacer()
                Text(duration.minuteSecond)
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
    /// 넓은 배치에서는 후광을 디스크가 있는 왼쪽으로 옮긴다.
    private func background(isWide: Bool, width: CGFloat) -> some View {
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
            .frame(width: isWide ? 520 : 440, height: isWide ? 520 : 440)
            .clipShape(Circle())
            .blur(radius: 90)
            .opacity(0.6)
            .offset(x: isWide ? -width * 0.22 : 0, y: isWide ? 0 : -140)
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

/// 재생 위치 막대. 끌거나 탭해서 이동한다.
///
/// 시스템 Slider를 쓰지 않는 이유: iOS 26 Slider는 손을 뗀 뒤에도 값이 관성으로 움직이고
/// onEditingChanged(false)가 오지 않는 경우가 있어 seek가 실행되지 않았다.
/// DragGesture의 onEnded는 항상 호출된다.
private struct ProgressScrubber: View {
    let time: TimeInterval
    let duration: TimeInterval
    let isScrubbing: Bool
    let onScrub: (TimeInterval) -> Void
    let onCommit: (TimeInterval) -> Void
    /// VoiceOver 증감 (초 단위)
    let onStep: (TimeInterval) -> Void

    private var fraction: Double {
        duration > 0 ? min(max(time / duration, 0), 1) : 0
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let barHeight: CGFloat = isScrubbing ? 10 : 6
            let thumb: CGFloat = isScrubbing ? 24 : 16

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                    .frame(height: barHeight)
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: max(barHeight, width * fraction), height: barHeight)
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .frame(width: thumb, height: thumb)
                    .offset(x: width * fraction - thumb / 2)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        onScrub(target(at: value.location.x, width: width))
                    }
                    .onEnded { value in
                        onCommit(target(at: value.location.x, width: width))
                    }
            )
            .animation(.spring(duration: 0.25), value: isScrubbing)
        }
        .frame(height: 28)
        .disabled(duration <= 0)
        .accessibilityElement()
        .accessibilityLabel("재생 위치")
        .accessibilityValue("\(time.minuteSecond) / \(duration.minuteSecond)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onStep(10)
            case .decrement: onStep(-10)
            @unknown default: break
            }
        }
    }

    private func target(at x: CGFloat, width: CGFloat) -> TimeInterval {
        guard width > 0 else { return 0 }
        return min(max(Double(x / width), 0), 1) * duration
    }
}
