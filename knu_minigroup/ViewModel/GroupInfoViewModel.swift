//
//  GroupInfoViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.GroupInfoViewModel 대응 — 소모임 가입 신청/취소 (Firebase 직접 갱신)
//

import Foundation
import Combine
import FirebaseDatabase

class GroupInfoViewModel {
    static let TYPE_REQUEST = 0

    static let TYPE_CANCEL = 1

    @Published private(set) var isLoading = false

    @Published private(set) var type: Int?

    @Published private(set) var message: String?

    // 운영자 이름
    @Published private(set) var author: String?

    let buttonType: Int

    let groupItem: GroupItem

    let key: String

    private let preferenceManager = PreferenceManager.shared

    private let userRepository: UserRepository

    init(groupItem: GroupItem, key: String, buttonType: Int, userRepository: UserRepository) {
        self.groupItem = groupItem
        self.key = key
        self.buttonType = buttonType
        self.author = groupItem.author
        self.userRepository = userRepository
        fetchAuthorName()
    }

    /// 그룹에 저장된 운영자 이름은 만들 당시의 값이라 지금 이름으로 바꿔 보여준다. 읽지 못하면 저장된 이름을 그대로 둔다.
    private func fetchAuthorName() {
        guard let authorUid = groupItem.authorUid, !authorUid.isEmpty else {
            return
        }
        userRepository.getUserName(uid: authorUid) { [weak self] result in
            if case .success(let name) = result, let name = name, !name.isEmpty {
                self?.author = name
            }
        }
    }

    func sendRequest() {
        isLoading = true
        if buttonType == GroupInfoViewModel.TYPE_REQUEST {
            insertGroupToFirebase()
        } else if buttonType == GroupInfoViewModel.TYPE_CANCEL {
            deleteUserInGroupFromFirebase()
        }
    }

    /// 그룹을 통째로 다시 쓰지 않고 내 항목만 갱신해 다른 멤버의 기록을 지우지 않는다. (Android와 동일)
    private func insertGroupToFirebase() {
        updateMembership(type: GroupInfoViewModel.TYPE_REQUEST, message: "신청완료") { [key, groupItem] uid, currentGroupItem in
            guard var members = currentGroupItem.map({ $0.members ?? [:] }) else {
                return nil
            }
            let isJoined = members[uid] == true // 그 사이 승인되었다면 승인 대기로 되돌리지 않는다
            let isApproved = isJoined || groupItem.joinType == "0"

            members[uid] = isApproved
            var childUpdates: [String: Any] = [
                "Groups/\(key)/members/\(uid)": isApproved,
                "Groups/\(key)/memberCount": members.count,
                "UserGroupList/\(uid)/\(key)": isApproved
            ]

            if !isJoined {
                // 자동가입이면 가입 시각, 승인제면 신청 시각 (승인할 때 다시 갱신된다)
                childUpdates["Groups/\(key)/joinTimes/\(uid)"] = ServerValue.timestamp()
            }
            return childUpdates
        }
    }

    /// 그룹이 이미 폐쇄되었더라도 내 목록에 남은 기록은 정리한다.
    private func deleteUserInGroupFromFirebase() {
        updateMembership(type: GroupInfoViewModel.TYPE_CANCEL, message: "신청취소") { [key] uid, currentGroupItem in
            var childUpdates: [String: Any] = ["UserGroupList/\(uid)/\(key)": NSNull()]

            if let members = currentGroupItem?.members, members[uid] != nil {
                childUpdates["Groups/\(key)/members/\(uid)"] = NSNull()
                childUpdates["Groups/\(key)/joinTimes/\(uid)"] = NSNull()
                childUpdates["Groups/\(key)/memberCount"] = members.count - 1
            }
            return childUpdates
        }
    }

    /// 그룹의 현재 값을 읽어 만든 변경 사항을 한 번에 반영한다. makeUpdates가 nil을 돌려주면 그룹이 없는 것으로 본다.
    private func updateMembership(type: Int, message: String, makeUpdates: @escaping (String, GroupItem?) -> [String: Any]?) {
        guard let uid = preferenceManager.user?.uid else {
            isLoading = false
            self.message = "로그인 정보를 찾을 수 없습니다."
            return
        }
        let databaseReference = Database.database().reference()

        databaseReference.child("Groups").child(key).observeSingleEvent(of: .value, with: { [weak self] dataSnapshot in
            guard let childUpdates = makeUpdates(uid, GroupItem(dictionary: dataSnapshot.value as? [String: Any])) else {
                self?.isLoading = false
                self?.message = "그룹 정보를 찾을 수 없습니다."
                return
            }
            databaseReference.updateChildValues(childUpdates) { error, _ in
                self?.isLoading = false
                if let error = error {
                    self?.message = error.localizedDescription
                } else {
                    self?.type = type
                    self?.message = message
                }
            }
        }, withCancel: { [weak self] error in
            self?.isLoading = false
            self?.message = error.localizedDescription
        })
    }
}
