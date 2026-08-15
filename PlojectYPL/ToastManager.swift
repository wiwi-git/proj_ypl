//
//  ToastManager.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/10/26.
//

import SwiftUI

@MainActor// Swift 동시성(Concurrency) 모델에서 특정 코드(함수, 클래스, 구조체 등)가 항상 메인 스레드(Main Thread)에서 실행되도록 보장해 주는 안전장치
final class ToastManager: ObservableObject {
    
    static let shared = ToastManager()
    
    @Published private(set) var message: String?
    
    private var dismissTask: Task<Void, Never>?
    
    private init() {}
    
    func show(
        _ message: String,
        duration: TimeInterval = 2
    ) {
        // 기존에 예약된 dismiss 취소
        dismissTask?.cancel()
        
        self.message = message
        
        dismissTask = Task {
            try? await Task.sleep(
                for: .seconds(duration)
            )
            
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


struct ToastModifier: ViewModifier {
    
    @ObservedObject private var toastManager = ToastManager.shared
    
    func body(content: Content) -> some View {
        content
            .overlay {
                if let message = toastManager.message {
                    ToastView(message: message)
                        .transition(
                            .move(edge: .bottom)
                            .combined(with: .opacity)
                        )
                }
            }
            .animation(
                .easeInOut(duration: 0.25),
                value: toastManager.message
            )
    }
}


private struct ToastView: View {
    @Environment(\.colorScheme) private var colorScheme

    let message: String
    
    var body: some View {
        Text(message)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                colorScheme == .dark
                    ? Color.white.opacity(0.2)
                    : Color.black.opacity(0.8)
            )            .clipShape(Capsule())
            .frame(maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, 40)
            .allowsHitTesting(false)
    }
}
