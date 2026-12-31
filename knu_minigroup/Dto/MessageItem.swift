//
//  MessageItem.swift
//  knu_minigroup
//
//  Android의 dto.MessageItem 대응
//

import UIKit

struct MessageItem {
    var from: String?

    var name: String?

    var message: String?

    var type: String?

    var seen: Bool = false

    var timestamp: Int64 = 0

    // 이미지 메시지일 때만 있는 Storage 다운로드 URL
    var image: String?

    // 파일 메시지일 때만 있는 Storage 다운로드 URL과 원래 이름, 크기
    var fileUrl: String?

    var fileName: String?

    var fileSize: Int64 = 0

    // 내가 보내는 이미지는 업로드 전부터 기기의 사진으로 보여준다
    var localImage: UIImage?

    var isSending = false

    var isFailed = false

    init(from: String?, name: String?, message: String?, type: String?, seen: Bool, timestamp: Int64) {
        self.from = from
        self.name = name
        self.message = message
        self.type = type
        self.seen = seen
        self.timestamp = timestamp
    }

    init?(dictionary: [String: Any]?) {
        guard let dictionary = dictionary else {
            return nil
        }
        self.from = dictionary["from"] as? String
        self.name = dictionary["name"] as? String
        self.message = dictionary["message"] as? String
        self.type = dictionary["type"] as? String
        self.seen = dictionary["seen"] as? Bool ?? false
        self.timestamp = dictionary["timestamp"] as? Int64 ?? Int64(dictionary["timestamp"] as? Int ?? 0)
        self.image = dictionary["image"] as? String
        self.fileUrl = dictionary["fileUrl"] as? String
        self.fileName = dictionary["fileName"] as? String
        self.fileSize = (dictionary["fileSize"] as? NSNumber)?.int64Value ?? 0
    }

    var dictionary: [String: Any] {
        var map = [String: Any]()

        map["from"] = from
        map["name"] = name
        map["message"] = message
        map["type"] = type
        map["seen"] = seen
        map["timestamp"] = timestamp
        map["image"] = image
        map["fileUrl"] = fileUrl
        map["fileName"] = fileName
        map["fileSize"] = isFile ? fileSize : nil
        return map
    }
}

extension MessageItem {
    // 채팅 목록, 알림, 이미지와 파일을 모르는 이전 버전 앱에서도 어떤 메시지인지 알 수 있게 본문 앞에 붙인다
    private static let imagePrefix = "[이미지]"

    private static let filePrefix = "[파일]"

    private static let fileHost = "firebasestorage.googleapis.com"

    var isImage: Bool {
        return image != nil || type == "image"
    }

    // 말풍선에 보여줄 글. 이미지 메시지면 앞에 붙인 표시를 뺀다
    var displayMessage: String {
        let text = message ?? ""

        return isImage && text.hasPrefix(MessageItem.imagePrefix)
            ? text.dropFirst(MessageItem.imagePrefix.count).trimmingCharacters(in: .whitespaces)
            : text
    }

    static func imageMessage(text: String) -> String {
        return "\(imagePrefix) \(text)".trimmingCharacters(in: .whitespaces)
    }

    static func fileMessage(fileName: String) -> String {
        return "\(filePrefix) \(fileName)"
    }

    var isFile: Bool {
        return fileName != nil
    }

    // 글 없이 이미지만 보냈거나 파일이면 말풍선을 숨긴다
    var isBubbleVisible: Bool {
        return !isFile && !(isImage && displayMessage.isEmpty)
    }

    var fileSizeText: String {
        return ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }

    // 메시지에 적힌 주소는 상대가 쓴 값이므로 우리가 올린 저장소 주소일 때만 연다
    var downloadUrl: URL? {
        let url = fileUrl.flatMap { URL(string: $0) }

        return url?.scheme == "https" && url?.host == MessageItem.fileHost ? url : nil
    }

    var fileOpenMessage: String {
        return "\(fileName ?? "") (\(fileSizeText))\n브라우저에서 파일을 내려받습니다. 모르는 사람이 보낸 파일은 주의해 주세요."
    }
}
