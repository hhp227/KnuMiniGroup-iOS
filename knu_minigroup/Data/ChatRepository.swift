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

    func leaveChatRoom(currentUserUid: String, receiver: String, callback: @escaping Callback<Void>) {
        chatRemoteDataSource.leaveChatRoom(currentUserUid: currentUserUid, receiver: receiver, callback: callback)
    }
}
