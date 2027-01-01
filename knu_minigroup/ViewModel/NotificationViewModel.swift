//
//  NotificationViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.NotificationViewModel 대응 — 알림 목록 + 안 읽은 알림 여부
//

import Foundation
import Combine

class NotificationViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var notificationItemList = [(key: String, value: NotificationItem)]()

    @Published private(set) var message: String?

    private let notificationRepository: NotificationRepository

    private let preferenceManager = PreferenceManager.shared

    var user: User? {
        return preferenceManager.user
    }

    init(notificationRepository: NotificationRepository) {
        self.notificationRepository = notificationRepository
    }

    deinit {
        notificationRepository.removeObserver()
    }

    func observeNotifications() {
        guard let uid = user?.uid else {
            return
        }
        notificationRepository.observeNotifications(uid: uid) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let notificationItemList):
                self?.isLoading = false
                self?.notificationItemList = notificationItemList
            case .failure:
                self?.isLoading = false
                self?.message = "알림을 불러오지 못했습니다."
            }
        }
    }

    func markAsRead(key: String) {
        if let uid = user?.uid {
            notificationRepository.markAsRead(uid: uid, key: key)
        }
    }
}
