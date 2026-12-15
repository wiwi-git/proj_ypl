//
//  TimeInterval+Format.swift
//  PlojectYPL
//

import Foundation

extension TimeInterval {
    /// 83.4 → "1:23"
    var minuteSecond: String {
        let total = Int(isFinite ? max(self, 0) : 0)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
