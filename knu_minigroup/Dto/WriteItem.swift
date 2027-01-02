//
//  WriteItem.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2022/09/27.
//  Copyright © 2022 홍희표. All rights reserved.
//

import Foundation
import UIKit

enum WriteItem {
    case TextItem(String, String)
    case ImageItem(UIImage)
    case RemoteImageItem(String) // 수정할 글에 이미 올라가 있는 이미지의 URL
    case VideoItem(YouTubeItem)
    case PollAttachment(PollItem)
}
