//
//  Track.swift
//  PlojectYPL
//
//  Created by 위대연 on 10/24/24.
//

import UIKit

/// 라이브러리 폴더에 있는 음악 파일 하나.
/// 파일 URL을 id로 써서 목록을 다시 불러와도 같은 곡은 같은 id를 유지한다.
struct Track: Identifiable, Equatable {
    let url: URL
    var title: String
    var artist: String
    var artwork: UIImage?

    var id: URL { url }
}
