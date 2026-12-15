//
//  Toast.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/10/26.
//

import SwiftUI

/// 어디서든 `ToastManager.shared.show("...")`로 화면 상단에 짧은 메시지를 띄운다.
/// 루트 뷰에 `.toast()`를 한 번 붙여두면 된다.
@Observable
@MainActor
final class ToastManager {
    static let shared = ToastManager()

    private(set) var message: String?
    @ObservationIgnored private var dismissTask: Task<Void, Never>?

    private init() {}

    func show(_ message: String, duration: TimeInterval = 2) {
        dismissTask?.cancel()
        self.message = message
        dismissTask = Task {
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            self.message = nil
        }
    }

    func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        message = nil
    }
}

extension View {
    func toast() -> some View {
        modifier(ToastModifier())
    }
}

private struct ToastModifier: ViewModifier {
    func body(content: Content) -> some View {
        let message = ToastManager.shared.message
        content
            .overlay(alignment: .top) {
                if let message {
                    ToastView(message: message)
                        .padding(.top, 4)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: message)
    }
}

private struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .padding(.horizontal, 24)
            .allowsHitTesting(false)
    }
}
