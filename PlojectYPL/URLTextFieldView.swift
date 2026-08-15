//
//  URLTextFieldView.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/10/26.
//

import SwiftUI

struct URLTextFieldView: View {
    @Binding var text: String
    var placeholder: String = "URL"

    var body: some View {
        TextField(placeholder, text: $text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .keyboardType(.URL)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.gray, lineWidth: 1)
            )
    }
}
