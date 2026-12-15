//
//  PlayMode.swift
//  PlojectYPL
//

/// 반복 재생 모드. `next`로 normal → loopAll → loopOne → normal 순서로 순환한다.
enum PlayMode: CaseIterable {
    /// 목록을 끝까지 한 번 재생하고 멈춤
    case normal
    /// 목록이 끝나면 처음부터 다시
    case loopAll
    /// 현재 곡만 반복
    case loopOne

    var next: PlayMode {
        let all = Self.allCases
        let index = all.firstIndex(of: self)!
        return all[(index + 1) % all.count]
    }

    var title: String {
        switch self {
        case .normal: "반복 안 함"
        case .loopAll: "전체 반복"
        case .loopOne: "한 곡 반복"
        }
    }

    var symbolName: String {
        switch self {
        case .normal, .loopAll: "repeat"
        case .loopOne: "repeat.1"
        }
    }
}
