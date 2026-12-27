//
//  NotificationRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.NotificationRemoteDataSource 대응 — 알림 생성과 푸시 발송은 서버가 하고, 앱은 읽기와 읽음 처리만 한다
//

import Foundation
import FirebaseDatabase
import FirebaseMessaging

class NotificationRemoteDataSource {
    private let notificationReference = Database.database().reference(withPath: "Notifications")

    private let tokenReference = Database.database().reference(withPath: "FcmTokens")

    private var observedReference: DatabaseReference?

    private var observerHandle: DatabaseHandle?

    func observeNotifications(uid: String, callback: @escaping Callback<[(key: String, value: NotificationItem)]>) {
        callback(.loading)
        observe(notificationReference.child(uid), onChange: { dataSnapshot in
            var notificationItemList = [(key: String, value: NotificationItem)]()

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if let value = NotificationItem(dictionary: snapshot.value as? [String: Any]) {
                    notificationItemList.append((key: snapshot.key, value: value))
                }
            }
            callback(.success(notificationItemList.sorted { $0.value.timestamp > $1.value.timestamp }))
        }, onCancel: { error in
            callback(.failure(error))
        })
    }

    // 채팅방을 보고 있는 동안 그 방의 알림이 새로 와도 읽음으로 유지한다
    func keepAsRead(uid: String, key: String) {
        observe(notificationReference.child(uid).child(key), onChange: { dataSnapshot in
            if dataSnapshot.childSnapshot(forPath: "read").value as? Bool == false {
                dataSnapshot.ref.child("read").setValue(true)
            }
        }, onCancel: { _ in })
    }

    func removeObserver() {
        if let handle = observerHandle {
            observedReference?.removeObserver(withHandle: handle)
        }
        observedReference = nil
        observerHandle = nil
    }

    func markAsRead(uid: String, key: String) {
        notificationReference.child(uid).child(key).child("read").setValue(true)
    }

    // APNs 토큰을 아직 받지 못했으면 실패하고, 받은 뒤 MessagingDelegate로 다시 전달된다
    func registerToken(uid: String) {
        Messaging.messaging().token { token, _ in
            if let token = token {
                self.registerToken(uid: uid, token: token)
            }
        }
    }

    func registerToken(uid: String, token: String) {
        tokenReference.child(uid).child(token).setValue(ServerValue.timestamp())
    }

    // 로그아웃한 기기로 이전 사용자의 푸시가 가지 않도록 토큰을 지운다
    func unregisterToken(uid: String) {
        let tokenReference = self.tokenReference

        Messaging.messaging().token { token, _ in
            if let token = token {
                tokenReference.child(uid).child(token).removeValue()
                Messaging.messaging().deleteToken { _ in }
            }
        }
    }

    private func observe(_ reference: DatabaseReference, onChange: @escaping (DataSnapshot) -> Void, onCancel: @escaping (Error) -> Void) {
        removeObserver()
        observedReference = reference
        observerHandle = reference.observe(.value, with: onChange, withCancel: onCancel)
    }
}
