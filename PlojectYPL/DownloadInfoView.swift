//
//  DownloadInfoView.swift
//  PlojectYPL
//
//  Created by 위대연 on 8/12/26.
//

import SwiftUI

struct DownloadInfoView: View {
    
    var thumbnail: ThumbnailResponse
    
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            AsyncImage(url: URL(string: thumbnail.imageURL ?? "")) { img in
                img
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                ProgressView()
            }
            .frame(
                width: UIScreen.main.bounds.width / 3,
                height: UIScreen.main.bounds.width / 3 * 9 / 16
            )
            .clipped()
            
            VStack(alignment: .leading, spacing: 4) {
                Text(thumbnail.title ?? "")
                Text(thumbnail.author ?? "")
            }
            
            Spacer()
        }
    }
}
