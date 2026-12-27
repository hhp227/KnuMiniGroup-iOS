//
//  NotificationRepository.swift
//  knu_minigroup
//
//  Android의 data.NotificationRepository 대응
//

import Foundation

class NotificationRepository {
    private let notificationRemoteDataSource = NotificationRemoteDataSource()

    func observeNotifications(uid: String, callback: @escaping Callback<[(key: String, value: NotificationItem)]>) {
        notificationRemoteDataSource.observeNotifications(uid: uid, callback: callback)
    }

    func keepAsRead(uid: String, key: String) {
        notificationRemoteDataSource.keepAsRead(uid: uid, key: key)
    }

    func removeObserver() {
        notificationRemoteDataSource.removeObserver()
    }

    func markAsRead(uid: String, key: String) {
        notificationRemoteDataSource.markAsRead(uid: uid, key: key)
    }

    func registerToken(uid: String) {
        notificationRemoteDataSource.registerToken(uid: uid)
    }

    func registerToken(uid: String, token: String) {
        notificationRemoteDataSource.registerToken(uid: uid, token: token)
    }

    func unregisterToken(uid: String) {
        notificationRemoteDataSource.unregisterToken(uid: uid)
    }
}
