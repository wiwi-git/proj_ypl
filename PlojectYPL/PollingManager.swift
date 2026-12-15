//
//  PollingManager.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/13/26.
//

import Foundation

enum TaskResult {
    case completed
    case timeout
}


final class PollingManager: ObservableObject {
    
    // TODO: 타스크를 하나만 가지고 운영한다만 아이디를 줘서 여러개 관리하는것도 나쁘지 않을듯?
    private var task: Task<Void, Never>?
    @Published private(set) var result: TaskResult?
    /**
     * - note : TimeInterval은 초단위
     */
    func start(
        interval: TimeInterval,
        timeout: TimeInterval,
        action: @escaping () async -> Void
    ) {
        stop()
        
        
        task = Task {
            await withTaskGroup(of: TaskResult.self) { group in
                group.addTask {
                    await self.repeatRequest(action: action, interval: interval)
                    return .completed
                }
                
                group.addTask {
                    do {
                        try await Task.sleep(for: .seconds(timeout))
                    } catch {
                        return .completed
                    }
                    
                    return .timeout
                }
                
                guard let result = await group.next() else {
                    return
                }
                
                switch result {
                case .completed:
                    print("작업끝!")
                case .timeout:
                    print("timeout")
                }
                
                group.cancelAll()
                
                await self.handleResult(result)
            }// group
        }
        
        

//        task = Task {
//            while !Task.isCancelled {
//                await action()
//
//                do {
//                    // TODO: 내 생각엔 그냥 작업끝에 지연시간주고 재귀호출로 하는게 맞지 않나 싶다. 뭔가 문제 생기면 수정하자. 지피티야 귀찮아서 그냥 쓰긴할거다만 이게 맞니?
//                    try await Task.sleep(for: .seconds(interval))
//                } catch {
//                    break
//                }
//            }
//        }
    }
    
    func handleResult(_ result: TaskResult) async {
        await MainActor.run {
            self.result = result
        }
    }
    
    private func repeatRequest(
        action: @escaping () async -> Void,
        interval: TimeInterval
    ) async {
        while !Task.isCancelled {
            await action()
            
            do {
                try await Task.sleep(for: .seconds(interval))
            } catch {
                print(error)
                return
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
