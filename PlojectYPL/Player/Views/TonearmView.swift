//
//  TonearmView.swift
//  PlojectYPL
//

import SwiftUI

/// LP 플레이어 톤암. 디스크와 같은 크기의 overlay로 얹는다.
/// 재생 중이면 바늘이 레코드 위로 내려오고, 멈추면 바깥으로 비켜난다.
struct TonearmView: View {
    let isOnRecord: Bool

    /// 회전축 위치 (디스크 크기 기준 비율). 디스크 오른쪽 위 모서리.
    private let pivot = UnitPoint(x: 0.97, y: 0.04)
    /// 바늘이 레코드 위에 있을 때 / 비켜났을 때 각도
    /// 바늘이 라벨이 아닌 홈 위(중심에서 약 30%)에 오도록
    private let onRecordAngle: Double = 16
    private let restAngle: Double = -10

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            let pivotPoint = CGPoint(x: size * pivot.x, y: size * pivot.y)

            ZStack {
                arm(size: size, pivot: pivotPoint)
                    .rotationEffect(.degrees(isOnRecord ? onRecordAngle : restAngle), anchor: pivot)

                base(size: size)
                    .position(pivotPoint)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.spring(duration: 0.7, bounce: 0.15), value: isOnRecord)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 회전하는 부분: 균형추 + 암 + 헤드셸
    private func arm(size: CGFloat, pivot: CGPoint) -> some View {
        let length = size * 0.62
        let bend = CGPoint(x: pivot.x, y: pivot.y + length * 0.82)
        let tip = CGPoint(x: pivot.x - size * 0.045, y: pivot.y + length)

        return ZStack {
            // 균형추
            Capsule()
                .fill(LinearGradient(colors: [Color(white: 0.42), Color(white: 0.18)], startPoint: .leading, endPoint: .trailing))
                .frame(width: size * 0.055, height: size * 0.085)
                .position(x: pivot.x, y: pivot.y - size * 0.05)

            // 암
            Path { path in
                path.move(to: pivot)
                path.addLine(to: bend)
                path.addLine(to: tip)
            }
            .stroke(
                LinearGradient(colors: [Color(white: 0.96), Color(white: 0.62)], startPoint: .leading, endPoint: .trailing),
                style: StrokeStyle(lineWidth: size * 0.02, lineCap: .round, lineJoin: .round)
            )
            .shadow(color: .black.opacity(0.3), radius: 4, x: 2, y: 4)

            // 헤드셸 (바늘이 달린 머리)
            RoundedRectangle(cornerRadius: size * 0.012, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.32), Color(white: 0.12)], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.06, height: size * 0.095)
                .overlay(alignment: .bottom) {
                    // 바늘 끝 포인트
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: size * 0.016, height: size * 0.016)
                        .padding(.bottom, size * 0.012)
                }
                .rotationEffect(.degrees(20))
                .shadow(color: .black.opacity(0.35), radius: 4, x: 2, y: 4)
                .position(x: tip.x - size * 0.006, y: tip.y + size * 0.032)
        }
    }

    /// 고정된 축 받침 (유리 원판)
    private func base(size: CGFloat) -> some View {
        Circle()
            .fill(.regularMaterial)
            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1))
            .overlay(
                Circle()
                    .fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .padding(size * 0.028)
            )
            .frame(width: size * 0.12, height: size * 0.12)
            .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
    }
}

#Preview {
    @Previewable @State var playing = true
    VStack {
        ArtworkView(image: nil, showsGrooves: true)
            .overlay { TonearmView(isOnRecord: playing) }
            .frame(width: 300)
        Button(playing ? "멈춤" : "재생") { playing.toggle() }
    }
}
