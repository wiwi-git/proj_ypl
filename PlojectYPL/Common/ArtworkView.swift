//
//  ArtworkView.swift
//  PlojectYPL
//

import SwiftUI

/// 정사각형 앨범아트. 이미지가 없으면 음표 아이콘을 보여준다.
struct ArtworkView: View {
    let image: UIImage?
    var cornerRadius: CGFloat = 6

    var body: some View {
        Rectangle()
            .fill(Color(.tertiarySystemFill))
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    GeometryReader { proxy in
                        Image(systemName: "music.note")
                            .font(.system(size: proxy.size.width * 0.4, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

#Preview {
    HStack {
        ArtworkView(image: nil).frame(width: 48)
        ArtworkView(image: nil, cornerRadius: 16).frame(width: 200)
    }
}
