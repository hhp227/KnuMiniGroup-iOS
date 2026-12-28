//
//  ChatRoomItem.swift
//  knu_minigroup
//
//  Android의 dto.ChatRoomItem 대응 — 채팅 목록의 한 줄
//

import Foundation

struct ChatRoomItem {
    // 그룹 채팅방이면 그룹 key, 1:1 채팅방이면 상대방 uid
    let receiver: String

    let isGroupChat: Bool

    let name: String

    let image: String?

    let message: String?

    let timestamp: Int64

    // 내가 아직 읽지 않은 메시지 수
    var unreadCount = 0
}
