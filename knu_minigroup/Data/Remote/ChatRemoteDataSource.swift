//
//  ChatRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.ChatRemoteDataSource 대응 (Firebase)
//

import Foundation
import FirebaseDatabase
import FirebaseStorage

class ChatRemoteDataSource {
    // 채팅 목록에서 안 읽은 메시지를 세는 범위. 화면에는 99+까지만 표시한다
    private static let unreadLimit: UInt = 100

    // 기본값(10분)이면 연결이 끊겼을 때 전송 중 상태가 너무 오래 이어진다
    private static let maxUploadRetryTime: TimeInterval = 60

    // Content-Disposition 헤더에 그대로 쓸 수 있는 글자. 나머지는 퍼센트 인코딩한다
    private static let fileNameCharacters = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._")

    private let databaseReference = Database.database().reference(withPath: "Messages")

    private var messageAddedHandle: DatabaseHandle?

    private var observedMessagesReference: DatabaseReference?

    private var readStatusObservers = [(reference: DatabaseReference, handle: DatabaseHandle)]()

    // 채팅 목록이 구독 중인 곳. 그룹 채팅방은 그룹 key별로, 나머지는 따로 모은다
    private var chatRoomListObservers = [(query: DatabaseQuery, handle: DatabaseHandle)]()

    private var groupChatRoomObservers = [String: [(query: DatabaseQuery, handle: DatabaseHandle)]]()

    // Android ChildEventListener(onChildAdded) 대응 — afterKey 이후에 추가되는 메시지를 실시간 수신
    func observeNewMessages(currentUserUid: String, receiver: String, isGroupChat: Bool, afterKey: String?, onMessageAdded: @escaping (String, MessageItem) -> Void) {
        removeMessageObserver()
        let reference = isGroupChat
            ? databaseReference.child(receiver)
            : databaseReference.child(currentUserUid).child(receiver)
        var query: DatabaseQuery = reference.queryOrderedByKey()

        if let afterKey = afterKey {
            query = query.queryStarting(afterValue: afterKey)
        }
        observedMessagesReference = reference
        messageAddedHandle = query.observe(.childAdded, with: { dataSnapshot in
            if let value = MessageItem(dictionary: dataSnapshot.value as? [String: Any]) {
                onMessageAdded(dataSnapshot.key, value)
            }
        })
    }

    func removeMessageObserver() {
        if let handle = messageAddedHandle {
            observedMessagesReference?.removeObserver(withHandle: handle)
        }
        messageAddedHandle = nil
        observedMessagesReference = nil
    }

    // 참여자들이 어디까지 읽었는지 실시간 수신한다. 읽지 못하면 알리지 않아 안 읽은 사람 수만 표시되지 않는다
    func observeReadStatus(currentUserUid: String, receiver: String, isGroupChat: Bool, onChange: @escaping (ReadStatus) -> Void) {
        removeReadStatusObserver()
        if !currentUserUid.isEmpty && !receiver.isEmpty {
            let readReference = databaseReference.child("reads").child(receiver)

            if isGroupChat {
                // 멤버와 읽은 위치를 모두 받은 뒤부터 알린다
                var joinTimes: [String: Int64]?
                var lastReadKeys: [String: String]?
                let notify = {
                    if let joinTimes = joinTimes, let lastReadKeys = lastReadKeys {
                        onChange(ReadStatus(joinTimes: joinTimes, lastReadKeys: lastReadKeys))
                    }
                }

                addReadStatusObserver(Database.database().reference().child("Groups").child(receiver)) { dataSnapshot in
                    var newJoinTimes = [String: Int64]()

                    for case let snapshot as DataSnapshot in dataSnapshot.childSnapshot(forPath: "members").children {
                        // 값이 false면 아직 가입 승인을 기다리는 사람이다
                        if snapshot.value as? Bool == true {
                            let joinTime = dataSnapshot.childSnapshot(forPath: "joinTimes/\(snapshot.key)").value as? NSNumber

                            newJoinTimes[snapshot.key] = joinTime?.int64Value ?? 0
                        }
                    }
                    joinTimes = newJoinTimes
                    notify()
                }
                addReadStatusObserver(readReference) { dataSnapshot in
                    var newLastReadKeys = [String: String]()

                    for case let snapshot as DataSnapshot in dataSnapshot.children {
                        newLastReadKeys[snapshot.key] = snapshot.value as? String
                    }
                    lastReadKeys = newLastReadKeys
                    notify()
                }
            } else {
                addReadStatusObserver(readReference.child(currentUserUid)) { dataSnapshot in
                    let lastReadKeys = (dataSnapshot.value as? String).map { [receiver: $0] } ?? [:]

                    onChange(ReadStatus(joinTimes: [receiver: 0], lastReadKeys: lastReadKeys))
                }
            }
        }
    }

    private func addReadStatusObserver(_ reference: DatabaseReference, onValue: @escaping (DataSnapshot) -> Void) {
        readStatusObservers.append((reference, reference.observe(.value, with: onValue)))
    }

    func removeReadStatusObserver() {
        readStatusObservers.forEach { $0.reference.removeObserver(withHandle: $0.handle) }
        readStatusObservers.removeAll()
    }

    // messageKey까지 읽었다고 기록한다. reads는 채팅방이 아니라 읽음 기록을 모아 둔 칸이다.
    // 그 아래는 메시지와 같은 방식으로 그룹은 {그룹 key}/{읽은 사람}, 1:1은 {읽은 사람}/{상대}다
    func markAsRead(currentUserUid: String, receiver: String, isGroupChat: Bool, messageKey: String) {
        if !currentUserUid.isEmpty && !receiver.isEmpty {
            let reference = databaseReference.child("reads")

            (isGroupChat ? reference.child(receiver).child(currentUserUid) : reference.child(currentUserUid).child(receiver)).setValue(messageKey)
        }
    }

    // 1:1 채팅방에서 내 쪽 대화만 지운다. 상대방 쪽(Messages/{상대}/{나})은 건드리지 않는다
    func leaveChatRoom(currentUserUid: String, receiver: String, callback: @escaping Callback<Void>) {
        // 빈 경로로 지우면 상위 노드가 통째로 지워진다
        if !currentUserUid.isEmpty && !receiver.isEmpty {
            callback(.loading)
            databaseReference.child(currentUserUid).child(receiver).removeValue { error, _ in
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(()))
                }
            }
        } else {
            callback(.failure(AppError(message: "채팅 대상 정보가 없습니다.")))
        }
    }

    // 채팅 목록에 보이는 내용(새 메시지, 읽음 기록, 그룹 정보, 가입한 그룹)이 바뀔 때마다 onChange를 부른다. 구독을 시작한 직후에도 불린다.
    // fetchChatRoomList가 읽는 곳을 그대로 구독하므로, 구독 중에 목록을 다시 읽으면 서버에 새로 요청하지 않고 받아 둔 데이터를 쓴다.
    // 읽지 못하는 곳이 있어도 목록 자체는 fetchChatRoomList가 처리하므로 실패는 알리지 않는다
    func observeChatRoomList(currentUserUid: String, onChange: @escaping () -> Void) {
        removeChatRoomListObserver()
        if !currentUserUid.isEmpty {
            let groupListQuery = Database.database().reference().child("UserGroupList").child(currentUserUid).queryOrderedByValue().queryEqual(toValue: true)

            chatRoomListObservers = [databaseReference.child(currentUserUid), databaseReference.child("reads").child(currentUserUid)].map { reference in
                (reference, reference.observe(.value, with: { _ in onChange() }))
            }
            chatRoomListObservers.append((groupListQuery, groupListQuery.observe(.value, with: { [weak self] dataSnapshot in
                let groupKeys = Set(dataSnapshot.children.compactMap { ($0 as? DataSnapshot)?.key })

                self?.updateGroupChatRoomObservers(currentUserUid: currentUserUid, groupKeys: groupKeys, onChange: onChange)
                onChange()
            })))
        }
    }

    func removeChatRoomListObserver() {
        (chatRoomListObservers + groupChatRoomObservers.values.flatMap { $0 }).forEach { $0.query.removeObserver(withHandle: $0.handle) }
        chatRoomListObservers.removeAll()
        groupChatRoomObservers.removeAll()
    }

    // 새로 가입한 그룹은 구독하고 탈퇴한 그룹은 구독을 끊는다
    private func updateGroupChatRoomObservers(currentUserUid: String, groupKeys: Set<String>, onChange: @escaping () -> Void) {
        for groupKey in Set(groupChatRoomObservers.keys).subtracting(groupKeys) {
            groupChatRoomObservers.removeValue(forKey: groupKey)?.forEach { $0.query.removeObserver(withHandle: $0.handle) }
        }
        for groupKey in groupKeys where groupChatRoomObservers[groupKey] == nil {
            let queries: [DatabaseQuery] = [
                databaseReference.child(groupKey).queryOrderedByKey().queryLimited(toLast: ChatRemoteDataSource.unreadLimit),
                Database.database().reference().child("Groups").child(groupKey),
                databaseReference.child("reads").child(groupKey).child(currentUserUid)
            ]

            groupChatRoomObservers[groupKey] = queries.map { query in
                (query, query.observe(.value, with: { _ in onChange() }))
            }
        }
    }

    /// 가입한 그룹의 채팅방과 대화한 적이 있는 1:1 채팅방을 최근 메시지 순으로 모은다. 메시지가 없는 그룹은 뒤에 이름순으로 두고,
    /// 한쪽만 실패하면 읽은 쪽이라도 보여준다.
    func fetchChatRoomList(currentUserUid: String, callback: @escaping Callback<[ChatRoomItem]>) {
        var chatRoomItemList = [ChatRoomItem]()
        var firstError: Error?
        var remaining = 2
        let complete: (Result<[ChatRoomItem], Error>) -> Void = { result in
            switch result {
            case .success(let itemList):
                chatRoomItemList += itemList
            case .failure(let error):
                firstError = firstError ?? error
            }
            remaining -= 1
            if remaining == 0 {
                if chatRoomItemList.isEmpty, let error = firstError {
                    callback(.failure(error))
                } else {
                    callback(.success(chatRoomItemList.sorted { $0.timestamp != $1.timestamp ? $0.timestamp > $1.timestamp : $0.name < $1.name }))
                }
            }
        }

        callback(.loading)
        fetchGroupChatRoomList(currentUserUid: currentUserUid, completion: complete)
        fetchDirectChatRoomList(currentUserUid: currentUserUid, completion: complete)
    }

    private func fetchGroupChatRoomList(currentUserUid: String, completion: @escaping (Result<[ChatRoomItem], Error>) -> Void) {
        let query = Database.database().reference(withPath: "UserGroupList").child(currentUserUid).queryOrderedByValue().queryEqual(toValue: true)

        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            let groupKeys = dataSnapshot.children.compactMap { ($0 as? DataSnapshot)?.key }

            if !groupKeys.isEmpty {
                var chatRoomItemList = [ChatRoomItem]()
                var failedCount = 0
                var remaining = groupKeys.count

                for groupKey in groupKeys {
                    self.fetchGroupChatRoom(currentUserUid: currentUserUid, groupKey: groupKey) { result in
                        var lastError: Error?

                        switch result {
                        case .success(let chatRoomItem):
                            if let chatRoomItem = chatRoomItem {
                                chatRoomItemList.append(chatRoomItem)
                            }
                        case .failure(let error):
                            failedCount += 1
                            lastError = error
                        }
                        remaining -= 1
                        if remaining == 0 {
                            if failedCount == groupKeys.count, let error = lastError {
                                completion(.failure(error))
                            } else {
                                completion(.success(chatRoomItemList))
                            }
                        }
                    }
                }
            } else {
                completion(.success([]))
            }
        }, withCancel: { error in
            completion(.failure(error))
        })
    }

    // 아직 메시지가 없는 그룹은 메시지 없이(timestamp 0) 넘기고, 이미 폐쇄된 그룹이면 nil을 넘긴다
    private func fetchGroupChatRoom(currentUserUid: String, groupKey: String, completion: @escaping (Result<ChatRoomItem?, Error>) -> Void) {
        databaseReference.child(groupKey).queryOrderedByKey().queryLimited(toLast: ChatRemoteDataSource.unreadLimit).observeSingleEvent(of: .value, with: { dataSnapshot in
            let lastSnapshot = dataSnapshot.children.allObjects.last as? DataSnapshot
            let messageItem = MessageItem(dictionary: lastSnapshot?.value as? [String: Any])

            Database.database().reference(withPath: "Groups").child(groupKey).observeSingleEvent(of: .value, with: { groupSnapshot in
                let groupItem = GroupItem(dictionary: groupSnapshot.value as? [String: Any])

                if let groupItem = groupItem, let name = groupItem.name {
                    let complete: (Int) -> Void = { unreadCount in
                        completion(.success(ChatRoomItem(receiver: groupKey, isGroupChat: true, name: name, image: groupItem.image, message: messageItem?.message, timestamp: messageItem?.timestamp ?? 0, unreadCount: unreadCount)))
                    }

                    self.databaseReference.child("reads").child(groupKey).child(currentUserUid).observeSingleEvent(of: .value, with: { readSnapshot in
                        complete(ChatRemoteDataSource.countUnread(dataSnapshot, currentUserUid: currentUserUid, joinTime: groupItem.joinTimes?[currentUserUid] ?? 0, lastReadKey: readSnapshot.value as? String))
                    }, withCancel: { _ in
                        complete(0) // 읽음 기록을 못 읽어도 채팅방 자체는 보여준다
                    })
                } else {
                    completion(.success(nil))
                }
            }, withCancel: { error in
                completion(.failure(error))
            })
        }, withCancel: { error in
            completion(.failure(error))
        })
    }

    private static func countUnread(_ messageSnapshot: DataSnapshot, currentUserUid: String, joinTime: Int64, lastReadKey: String?) -> Int {
        return messageSnapshot.children.filter { child in
            if let snapshot = child as? DataSnapshot, let messageItem = MessageItem(dictionary: snapshot.value as? [String: Any]) {
                return ReadStatus.isUnread(key: snapshot.key, from: messageItem.from, timestamp: messageItem.timestamp, uid: currentUserUid, joinTime: joinTime, lastReadKey: lastReadKey)
            } else {
                return false
            }
        }.count
    }

    private func fetchDirectChatRoomList(currentUserUid: String, completion: @escaping (Result<[ChatRoomItem], Error>) -> Void) {
        databaseReference.child("reads").child(currentUserUid).observeSingleEvent(of: .value, with: { readSnapshot in
            self.fetchDirectChatRoomList(currentUserUid: currentUserUid, readSnapshot: readSnapshot, completion: completion)
        }, withCancel: { _ in
            self.fetchDirectChatRoomList(currentUserUid: currentUserUid, readSnapshot: nil, completion: completion)
        })
    }

    // 상대방 이름은 상대방이 보낸 가장 최근 메시지에서 찾고, 내가 보낸 메시지만 있으면 Users에서 읽는다.
    // 읽음 기록을 못 읽었으면 readSnapshot이 nil이고 안 읽은 메시지 수를 표시하지 않는다
    private func fetchDirectChatRoomList(currentUserUid: String, readSnapshot: DataSnapshot?, completion: @escaping (Result<[ChatRoomItem], Error>) -> Void) {
        databaseReference.child(currentUserUid).observeSingleEvent(of: .value, with: { dataSnapshot in
            let threadSnapshots = dataSnapshot.children.compactMap { $0 as? DataSnapshot }
            var chatRoomItemList = [ChatRoomItem]()
            var remaining = threadSnapshots.count
            let complete: (ChatRoomItem?) -> Void = { chatRoomItem in
                if let chatRoomItem = chatRoomItem {
                    chatRoomItemList.append(chatRoomItem)
                }
                remaining -= 1
                if remaining == 0 {
                    completion(.success(chatRoomItemList))
                }
            }

            if !threadSnapshots.isEmpty {
                for threadSnapshot in threadSnapshots {
                    let uid = threadSnapshot.key
                    let messageItemList = threadSnapshot.children.compactMap { MessageItem(dictionary: ($0 as? DataSnapshot)?.value as? [String: Any]) }
                    let name = messageItemList.last { $0.from != currentUserUid && !($0.name ?? "").isEmpty }?.name

                    let unreadCount = readSnapshot.map {
                        ChatRemoteDataSource.countUnread(threadSnapshot, currentUserUid: currentUserUid, joinTime: 0, lastReadKey: $0.childSnapshot(forPath: uid).value as? String)
                    } ?? 0

                    if let lastMessage = messageItemList.last {
                        let makeItem: (String) -> ChatRoomItem = { name in
                            ChatRoomItem(receiver: uid, isGroupChat: false, name: name, image: nil, message: lastMessage.message, timestamp: lastMessage.timestamp, unreadCount: unreadCount)
                        }

                        if let name = name {
                            complete(makeItem(name))
                        } else {
                            Database.database().reference(withPath: "Users").child(uid).observeSingleEvent(of: .value, with: { userSnapshot in
                                complete(makeItem(UserRemoteDataSource.resolveName(userSnapshot, uid: uid)))
                            }, withCancel: { _ in
                                complete(makeItem(uid)) // 이름을 못 읽어도 채팅방 자체는 보여준다
                            })
                        }
                    } else {
                        complete(nil)
                    }
                }
            } else {
                completion(.success([]))
            }
        }, withCancel: { error in
            completion(.failure(error))
        })
    }

    func fetchMessageList(currentUserUid: String, receiver: String, isGroupChat: Bool, cursor: String?, limit: Int, callback: @escaping Callback<[(key: String, value: MessageItem)]>) {
        var query: DatabaseQuery = isGroupChat
            ? databaseReference.child(receiver).queryOrderedByKey().queryLimited(toLast: UInt(limit))
            : databaseReference.child(currentUserUid).child(receiver).queryOrderedByKey().queryLimited(toLast: UInt(limit))

        if let cursor = cursor {
            query = query.queryEnding(atValue: cursor)
        }
        callback(.loading)
        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            var messageItemList = [(key: String, value: MessageItem)]()

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if let value = MessageItem(dictionary: snapshot.value as? [String: Any]) {
                    messageItemList.append((snapshot.key, value))
                }
            }
            callback(.success(messageItemList))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    // 채팅 이미지를 Storage에 올리고 다운로드 URL을 돌려준다
    func addChatImage(uid: String, imageData: Data, callback: @escaping Callback<String>) {
        let storageReference = createStorageReference(uid: uid, fileExtension: "jpg")
        let metadata = StorageMetadata()

        metadata.contentType = "image/jpeg"
        callback(.loading)
        storageReference.putData(imageData, metadata: metadata) { _, error in
            Self.fetchDownloadUrl(storageReference, uploadError: error, callback: callback)
        }
    }

    // 채팅 파일을 Storage에 올리고 다운로드 URL을 돌려준다
    func addChatFile(uid: String, file: LocalFile, callback: @escaping Callback<String>) {
        let storageReference = createStorageReference(uid: uid, fileExtension: file.url.pathExtension)
        let metadata = StorageMetadata()

        metadata.contentType = file.mimeType
        // 브라우저가 파일을 바로 열지 않고 원래 이름으로 내려받게 한다
        metadata.contentDisposition = "attachment; filename*=UTF-8''\(file.name.addingPercentEncoding(withAllowedCharacters: Self.fileNameCharacters) ?? "file")"
        callback(.loading)
        storageReference.putFile(from: file.url, metadata: metadata) { _, error in
            Self.fetchDownloadUrl(storageReference, uploadError: error, callback: callback)
        }
    }

    // 새 폴더는 Storage 규칙을 따로 열어야 하므로 이미 쓰고 있는 유저별 이미지 폴더에 올린다
    private func createStorageReference(uid: String, fileExtension: String) -> StorageReference {
        let storage = Storage.storage()
        let isValidExtension = fileExtension.range(of: "^[A-Za-z0-9]{1,10}$", options: .regularExpression) != nil
        let fileName = "chat_\(Int64(Date().timeIntervalSince1970 * 1000))" + (isValidExtension ? "." + fileExtension : "")

        storage.maxUploadRetryTime = Self.maxUploadRetryTime
        return storage.reference(withPath: "article_images").child(uid).child(fileName)
    }

    private static func fetchDownloadUrl(_ storageReference: StorageReference, uploadError: Error?, callback: @escaping Callback<String>) {
        if let uploadError = uploadError {
            callback(.failure(uploadError))
        } else {
            storageReference.downloadURL { url, error in
                DispatchQueue.main.async {
                    if let url = url {
                        callback(.success(url.absoluteString))
                    } else {
                        callback(.failure(error ?? AppError(message: "업로드에 실패했습니다.")))
                    }
                }
            }
        }
    }

    func sendMessage(user: User, receiver: String, isGroupChat: Bool, text: String) {
        sendMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, map: createMessageMap(user: user, text: text, type: "text"), onFailure: nil)
    }

    // 보낸 메시지의 key를 돌려준다. 서버가 메시지를 거절하면 onFailure를 부른다
    func sendImageMessage(user: User, receiver: String, isGroupChat: Bool, text: String, imageUrl: String, onFailure: @escaping (Error) -> Void) -> String? {
        var map = createMessageMap(user: user, text: text, type: "image")

        map["image"] = imageUrl
        return sendMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, map: map, onFailure: onFailure)
    }

    // 보낸 메시지의 key를 돌려준다. 서버가 메시지를 거절하면 onFailure를 부른다
    func sendFileMessage(user: User, receiver: String, isGroupChat: Bool, text: String, file: LocalFile, fileUrl: String, onFailure: @escaping (Error) -> Void) -> String? {
        var map = createMessageMap(user: user, text: text, type: "file")

        map["fileUrl"] = fileUrl
        map["fileName"] = file.name
        map["fileSize"] = file.size
        return sendMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, map: map, onFailure: onFailure)
    }

    private func createMessageMap(user: User, text: String, type: String) -> [String: Any] {
        var map = [String: Any]()

        map["from"] = user.uid
        map["name"] = user.name
        map["message"] = text
        map["type"] = type
        map["seen"] = false
        map["timestamp"] = Int64(Date().timeIntervalSince1970 * 1000)
        return map
    }

    @discardableResult
    private func sendMessage(user: User, receiver: String, isGroupChat: Bool, map: [String: Any], onFailure: ((Error) -> Void)?) -> String? {
        let completion: (Error?, DatabaseReference) -> Void = { error, _ in
            if let error = error {
                onFailure?(error)
            }
        }

        if isGroupChat {
            let messageReference = databaseReference.child(receiver).childByAutoId()

            messageReference.setValue(map, withCompletionBlock: completion)
            return messageReference.key
        } else {
            guard let uid = user.uid, let pushId = databaseReference.child(uid).child(receiver).childByAutoId().key else {
                return nil
            }
            let receiverPath = receiver + "/" + uid + "/"
            let senderPath = uid + "/" + receiver + "/"
            var messageMap = [String: Any]()

            messageMap[receiverPath + pushId] = map
            messageMap[senderPath + pushId] = map
            databaseReference.updateChildValues(messageMap, withCompletionBlock: completion)
            return pushId
        }
    }
}
