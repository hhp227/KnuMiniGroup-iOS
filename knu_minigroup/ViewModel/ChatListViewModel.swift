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

    private let chatRepository = ChatRepository()

    private let preferenceManager = PreferenceManager.shared

    func fetchChatRoomList() {
        if let uid = preferenceManager.user?.uid {
            chatRepository.fetchChatRoomList(currentUserUid: uid) { [weak self] result in
                switch result {
                case .loading:
                    self?.isLoading = true
                case .success(let chatRoomItemList):
                    self?.isLoading = false
                    self?.chatRoomItemList = chatRoomItemList
                case .failure:
                    self?.isLoading = false
                    self?.message = "채팅 목록을 불러오지 못했습니다."
                }
            }
        }
    }
}
