//
//  View.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/10/26.
//

import SwiftUI

extension View {
    
    func toast() -> some View {
        modifier(ToastModifier())
    }
}
