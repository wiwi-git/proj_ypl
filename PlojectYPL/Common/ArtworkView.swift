//
//  ArtworkView.swift
//  PlojectYPL
//

import SwiftUI

/// LP 가운데 라벨에 적을 글자
struct DiscLabel: Equatable {
    var title: String
    var artist: String
}

/// 앨범아트를 원형 디스크로 보여준다. 가운데 구멍과 유리 테두리가 있다.
/// 이미지가 없으면 포인트색 그라데이션 디스크.
struct ArtworkView: View {
    let image: UIImage?
    /// 큰 디스크에서만 홈(동심원)을 그린다
    var showsGrooves = false
    /// 있으면 가운데에 LP 라벨(제목/아티스트)을 그린다. 큰 디스크용.
    var label: DiscLabel?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size.width
            ZStack {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    LinearGradient(
                        colors: [Color.accentColor, Color(red: 0.10, green: 0.32, blue: 0.86)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }

                if showsGrooves {
                    ForEach([0.92, 0.78, 0.64, 0.5], id: \.self) { ratio in
                        Circle()
                            .stroke(.white.opacity(0.14), lineWidth: 1)
                            .frame(width: size * ratio, height: size * ratio)
                    }
                }

                if let label {
                    LabelView(label: label, size: size)
                }

                // 가운데 구멍. 라벨이 있으면 실제 LP처럼 작게.
                let hole = label == nil ? 0.16 : 0.05
                Circle()
                    .fill(Color(.systemBackground))
                    .frame(width: size * hole, height: size * hole)
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: max(size * 0.006, 0.5)))
                    .shadow(color: .black.opacity(0.2), radius: size * 0.01)
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: max(size * 0.006, 0.5)))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// LP 가운데 종이 라벨. 구멍 위에 제목, 아래에 아티스트.
private struct LabelView: View {
    let label: DiscLabel
    let size: CGFloat

    var body: some View {
        let diameter = size * 0.42
        Circle()
            .fill(Color(.systemBackground).opacity(0.92))
            .overlay(Circle().inset(by: diameter * 0.06).stroke(Color.accentColor.opacity(0.5), lineWidth: 1))
            .overlay(Circle().stroke(.black.opacity(0.08), lineWidth: 1))
            .frame(width: diameter, height: diameter)
            .overlay {
                VStack(spacing: 0) {
                    Text(Self.shortTitle(label.title))
                        .font(.system(size: size * 0.04, weight: .bold, design: .rounded))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .frame(width: diameter * 0.56, height: diameter * 0.24, alignment: .bottom)

                    Spacer().frame(height: size * 0.075)  // 구멍 자리

                    if !label.artist.isEmpty {
                        Text(label.artist)
                            .font(.system(size: size * 0.028, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: diameter * 0.5, height: diameter * 0.16, alignment: .top)
                    } else {
                        Spacer().frame(height: diameter * 0.16)
                    }
                }
                .foregroundStyle(.primary)
            }
    }

    /// 라벨용으로 제목을 줄인다. "[MV] 제목 (Official Video)" → "제목", 너무 길면 말줄임.
    static func shortTitle(_ title: String) -> String {
        var text = title
            .replacingOccurrences(of: #"\[[^\]]*\]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\([^)]*\)"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { text = title }
        let limit = 18
        return text.count > limit ? String(text.prefix(limit - 1)) + "…" : text
    }
}

/// 재생 중일 때 천천히 도는 디스크. 멈추면 그 각도에서 멈춘다.
struct SpinningDiscView: View {
    let image: UIImage?
    let isSpinning: Bool
    var showsGrooves = false
    var label: DiscLabel?
    /// 초당 회전 각도
    var speed: Double = 18

    @State private var baseAngle: Double = 0
    @State private var spinStart: Date?

    var body: some View {
        TimelineView(.animation(paused: !isSpinning)) { context in
            ArtworkView(image: image, showsGrooves: showsGrooves, label: label)
                .rotationEffect(.degrees(angle(at: context.date)))
        }
        .onAppear {
            if isSpinning { spinStart = .now }
        }
        .onChange(of: isSpinning) { _, spinning in
            if spinning {
                spinStart = .now
            } else {
                baseAngle = angle(at: .now)
                spinStart = nil
            }
        }
    }

    private func angle(at date: Date) -> Double {
        guard let spinStart else { return baseAngle }
        return (baseAngle + date.timeIntervalSince(spinStart) * speed).truncatingRemainder(dividingBy: 360)
    }
}

#Preview {
    HStack {
        ArtworkView(image: nil).frame(width: 48)
        SpinningDiscView(
            image: nil,
            isSpinning: true,
            showsGrooves: true,
            label: DiscLabel(title: "[MV] Morning Coffee (Official Video)", artist: "YPL Test Band")
        )
        .frame(width: 280)
    }
    .padding()
}
