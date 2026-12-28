//
//  ChatRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.ChatRemoteDataSource 대응 (Firebase)
//

import Foundation
import FirebaseDatabase

class ChatRemoteDataSource {
    private let databaseReference = Database.database().reference(withPath: "Messages")

    private var messageAddedHandle: DatabaseHandle?

    private var observedMessagesReference: DatabaseReference?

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
                    self.fetchGroupChatRoom(groupKey: groupKey) { result in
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
    private func fetchGroupChatRoom(groupKey: String, completion: @escaping (Result<ChatRoomItem?, Error>) -> Void) {
        databaseReference.child(groupKey).queryOrderedByKey().queryLimited(toLast: 1).observeSingleEvent(of: .value, with: { dataSnapshot in
            let lastSnapshot = dataSnapshot.children.allObjects.last as? DataSnapshot
            let messageItem = MessageItem(dictionary: lastSnapshot?.value as? [String: Any])

            Database.database().reference(withPath: "Groups").child(groupKey).observeSingleEvent(of: .value, with: { groupSnapshot in
                let groupItem = GroupItem(dictionary: groupSnapshot.value as? [String: Any])

                completion(.success(groupItem?.name.map {
                    ChatRoomItem(receiver: groupKey, isGroupChat: true, name: $0, image: groupItem?.image, message: messageItem?.message, timestamp: messageItem?.timestamp ?? 0)
                }))
            }, withCancel: { error in
                completion(.failure(error))
            })
        }, withCancel: { error in
            completion(.failure(error))
        })
    }

    // 상대방 이름은 상대방이 보낸 가장 최근 메시지에서 찾고, 내가 보낸 메시지만 있으면 Users에서 읽는다
    private func fetchDirectChatRoomList(currentUserUid: String, completion: @escaping (Result<[ChatRoomItem], Error>) -> Void) {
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

                    if let lastMessage = messageItemList.last {
                        let makeItem: (String) -> ChatRoomItem = { name in
                            ChatRoomItem(receiver: uid, isGroupChat: false, name: name, image: nil, message: lastMessage.message, timestamp: lastMessage.timestamp)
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

    func sendMessage(user: User, receiver: String, isGroupChat: Bool, text: String) {
        var map = [String: Any]()

        map["from"] = user.uid
        map["name"] = user.name
        map["message"] = text
        map["type"] = "text"
        map["seen"] = false
        map["timestamp"] = Int64(Date().timeIntervalSince1970 * 1000)
        if isGroupChat {
            databaseReference.child(receiver).childByAutoId().setValue(map)
        } else {
            guard let uid = user.uid, let pushId = databaseReference.child(uid).child(receiver).childByAutoId().key else {
                return
            }
            let receiverPath = receiver + "/" + uid + "/"
            let senderPath = uid + "/" + receiver + "/"
            var messageMap = [String: Any]()

            messageMap[receiverPath + pushId] = map
            messageMap[senderPath + pushId] = map
            databaseReference.updateChildValues(messageMap)
        }
    }
}
