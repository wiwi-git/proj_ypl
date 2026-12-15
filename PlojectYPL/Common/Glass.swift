//
//  Glass.swift
//  PlojectYPL
//

import SwiftUI

extension View {
    /// 유리 배경. iOS 26에서는 리퀴드 글래스, 그 이전 버전에서는 반투명 머티리얼 + 얇은 테두리.
    @ViewBuilder
    func glassBackground<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.25), lineWidth: 1))
        }
    }
}
