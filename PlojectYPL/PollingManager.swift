//
//  PollingManager.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/13/26.
//

import Foundation

final class PollingManager {
    
    // TODO: 타스크를 하나만 가지고 운영한다만 아이디를 줘서 여러개 관리하는것도 나쁘지 않을듯?
    private var task: Task<Void, Never>?

    func start(
        interval: TimeInterval,
        action: @escaping () async -> Void
    ) {
        stop()

        task = Task {
            while !Task.isCancelled {
                await action()

                do {
                    // TODO: 내 생각엔 그냥 작업끝에 지연시간주고 재귀호출로 하는게 맞지 않나 싶다. 뭔가 문제 생기면 수정하자. 지피티야 귀찮아서 그냥 쓰긴할거다만 이게 맞니?
                    try await Task.sleep(for: .seconds(interval))
                } catch {
                    break
                }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    deinit {
        task?.cancel()
    }
}
