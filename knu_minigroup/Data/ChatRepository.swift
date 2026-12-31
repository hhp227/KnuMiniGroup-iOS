//
//  ChatRepository.swift
//  knu_minigroup
//
//  Android의 data.ChatRepository 대응
//

import Foundation

class ChatRepository {
    private let chatRemoteDataSource = ChatRemoteDataSource()

    func fetchChatRoomList(currentUserUid: String, callback: @escaping Callback<[ChatRoomItem]>) {
        chatRemoteDataSource.fetchChatRoomList(currentUserUid: currentUserUid, callback: callback)
    }

    func observeChatRoomList(currentUserUid: String, onChange: @escaping () -> Void) {
        chatRemoteDataSource.observeChatRoomList(currentUserUid: currentUserUid, onChange: onChange)
    }

    func removeChatRoomListObserver() {
        chatRemoteDataSource.removeChatRoomListObserver()
    }

    func fetchMessageList(currentUserUid: String, receiver: String, isGroupChat: Bool, cursor: String?, limit: Int, callback: @escaping Callback<[(key: String, value: MessageItem)]>) {
        chatRemoteDataSource.fetchMessageList(currentUserUid: currentUserUid, receiver: receiver, isGroupChat: isGroupChat, cursor: cursor, limit: limit, callback: callback)
    }

    func observeNewMessages(currentUserUid: String, receiver: String, isGroupChat: Bool, afterKey: String?, onMessageAdded: @escaping (String, MessageItem) -> Void) {
        chatRemoteDataSource.observeNewMessages(currentUserUid: currentUserUid, receiver: receiver, isGroupChat: isGroupChat, afterKey: afterKey, onMessageAdded: onMessageAdded)
    }

    func removeMessageObserver() {
        chatRemoteDataSource.removeMessageObserver()
    }

    func observeReadStatus(currentUserUid: String, receiver: String, isGroupChat: Bool, onChange: @escaping (ReadStatus) -> Void) {
        chatRemoteDataSource.observeReadStatus(currentUserUid: currentUserUid, receiver: receiver, isGroupChat: isGroupChat, onChange: onChange)
    }

    func removeReadStatusObserver() {
        chatRemoteDataSource.removeReadStatusObserver()
    }

    func markAsRead(currentUserUid: String, receiver: String, isGroupChat: Bool, messageKey: String) {
        chatRemoteDataSource.markAsRead(currentUserUid: currentUserUid, receiver: receiver, isGroupChat: isGroupChat, messageKey: messageKey)
    }

    func sendMessage(user: User, receiver: String, isGroupChat: Bool, text: String) {
        chatRemoteDataSource.sendMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: text)
    }

    func addChatImage(uid: String, imageData: Data, callback: @escaping Callback<String>) {
        chatRemoteDataSource.addChatImage(uid: uid, imageData: imageData, callback: callback)
    }

    func sendImageMessage(user: User, receiver: String, isGroupChat: Bool, text: String, imageUrl: String, onFailure: @escaping (Error) -> Void) -> String? {
        return chatRemoteDataSource.sendImageMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: text, imageUrl: imageUrl, onFailure: onFailure)
    }

    func addChatFile(uid: String, file: LocalFile, callback: @escaping Callback<String>) {
        chatRemoteDataSource.addChatFile(uid: uid, file: file, callback: callback)
    }

    func sendFileMessage(user: User, receiver: String, isGroupChat: Bool, text: String, file: LocalFile, fileUrl: String, onFailure: @escaping (Error) -> Void) -> String? {
        return chatRemoteDataSource.sendFileMessage(user: user, receiver: receiver, isGroupChat: isGroupChat, text: text, file: file, fileUrl: fileUrl, onFailure: onFailure)
    }

    func leaveChatRoom(currentUserUid: String, receiver: String, callback: @escaping Callback<Void>) {
        chatRemoteDataSource.leaveChatRoom(currentUserUid: currentUserUid, receiver: receiver, callback: callback)
    }
}
