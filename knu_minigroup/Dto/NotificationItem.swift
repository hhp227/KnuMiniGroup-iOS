//
//  NotificationItem.swift
//  knu_minigroup
//
//  Android의 dto.NotificationItem 대응 — 서버(Cloud Functions)가 저장하는 알림
//

import Foundation

struct NotificationItem {
    static let typeChat = "CHAT"

    static let typeReply = "REPLY"

    var type: String

    var title: String?

    var body: String?

    var fromUserId: String?

    var fromUserName: String?

    // REPLY는 게시글 key, CHAT은 채팅 상대(그룹 key 또는 uid)
    var targetId: String

    var groupKey: String?

    var groupName: String?

    var groupChat: Bool

    var read: Bool

    var timestamp: Int64

    // 데이터베이스와 푸시가 같은 필드를 쓴다. 푸시는 모든 값이 문자열로 온다
    init?(dictionary: [String: Any]?) {
        guard let dictionary = dictionary, let type = dictionary["type"] as? String, let targetId = dictionary["targetId"] as? String else {
            return nil
        }
        self.type = type
        self.targetId = targetId
        self.title = dictionary["title"] as? String
        self.body = dictionary["body"] as? String
        self.fromUserId = dictionary["fromUserId"] as? String
        self.fromUserName = dictionary["fromUserName"] as? String
        self.groupKey = dictionary["groupKey"] as? String
        self.groupName = dictionary["groupName"] as? String
        self.groupChat = dictionary["groupChat"] as? Bool ?? (dictionary["groupChat"] as? String == "true")
        self.read = dictionary["read"] as? Bool ?? false
        self.timestamp = (dictionary["timestamp"] as? NSNumber)?.int64Value ?? 0
    }
}
