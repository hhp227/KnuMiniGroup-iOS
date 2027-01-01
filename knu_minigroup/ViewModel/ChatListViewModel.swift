//
//  ChatListViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.ChatListViewModel 대응 — 채팅 목록
//

import Foundation
import Combine

class ChatListViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var chatRoomItemList = [ChatRoomItem]()

    @Published private(set) var message: String?

    private let chatRepository: ChatRepository

    private let preferenceManager = PreferenceManager.shared

    // 메시지 하나에도 여러 곳이 함께 바뀌므로 잠깐 모았다가 한 번만 다시 읽는다
    private static let refreshDelay: TimeInterval = 0.3

    private var refreshWorkItem: DispatchWorkItem?

    private var requestId = 0

    init(chatRepository: ChatRepository) {
        self.chatRepository = chatRepository
    }

    // 메시지를 주고받거나 읽으면 목록을 다시 읽는다
    func observeChatRoomList() {
        if let uid = preferenceManager.user?.uid {
            chatRepository.observeChatRoomList(currentUserUid: uid) { [weak self] in
                self?.scheduleRefresh()
            }
        }
    }

    func removeChatRoomListObserver() {
        chatRepository.removeChatRoomListObserver()
        refreshWorkItem?.cancel()
        refreshWorkItem = nil
    }

    private func scheduleRefresh() {
        if refreshWorkItem == nil {
            let workItem = DispatchWorkItem { [weak self] in
                self?.refreshWorkItem = nil
                self?.fetchChatRoomList()
            }

            refreshWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.refreshDelay, execute: workItem)
        }
    }

    func fetchChatRoomList() {
        if let uid = preferenceManager.user?.uid {
            requestId += 1
            let requestId = self.requestId

            chatRepository.fetchChatRoomList(currentUserUid: uid) { [weak self] result in
                // 먼저 시작한 읽기가 늦게 끝나도 최신 목록을 덮지 않게 한다
                guard let self = self, requestId == self.requestId else {
                    return
                }
                switch result {
                case .loading:
                    self.isLoading = true
                case .success(let chatRoomItemList):
                    self.isLoading = false
                    self.chatRoomItemList = chatRoomItemList
                case .failure:
                    self.isLoading = false
                    self.message = "채팅 목록을 불러오지 못했습니다."
                }
            }
        }
    }
}
