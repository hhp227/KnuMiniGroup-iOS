//
//  UserRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.UserRemoteDataSource 대응
//

import Foundation
import FirebaseDatabase

class UserRemoteDataSource {
    private let groupKey: String?

    private var lastKey: String? = nil // 마지막으로 가져온 데이터의 키

    private(set) var isStopRequestMore = false

    init(groupKey: String? = nil) {
        self.groupKey = groupKey
    }

    func resetPaging() {
        lastKey = nil
        isStopRequestMore = false
    }

    /// 소모임 설정의 회원 목록. 관리자(그룹을 만든 사람), 가입대기, 회원 순으로 두고 같은 구분 안에서는 이름순으로 정렬한다.
    func getManagedMemberList(callback: @escaping Callback<[MemberItem]>) {
        guard let groupKey = groupKey, !groupKey.isEmpty else {
            callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
            return
        }
        callback(.loading)
        Database.database().reference(withPath: "Groups").child(groupKey).observeSingleEvent(of: .value, with: { dataSnapshot in
            guard let groupItem = GroupItem(dictionary: dataSnapshot.value as? [String: Any]) else {
                callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
                return
            }
            let members = groupItem.members ?? [:]
            let uidList = Array(members.keys)

            guard !uidList.isEmpty else {
                callback(.success([]))
                return
            }
            let usersReference = Database.database().reference(withPath: "Users")
            var rankedMembers = [(rank: Int, item: MemberItem)]()
            var remaining = uidList.count
            let complete: (String, String, String?) -> Void = { uid, name, email in
                let isAuthor = uid == groupItem.authorUid
                let isPending = !isAuthor && members[uid] == false
                let rank = isAuthor ? 0 : isPending ? 1 : 2
                // 가입 시각 기록이 생기기 전에 만든 그룹의 관리자는 그룹 생성 시각으로 대신한다
                let joinTime = groupItem.joinTimes?[uid] ?? (isAuthor && groupItem.timestamp > 0 ? groupItem.timestamp : nil)

                rankedMembers.append((rank, MemberItem(
                    uid: uid,
                    name: name,
                    dept: email,
                    div: ["관리자", "가입대기", "회원"][rank],
                    regDate: joinTime.map(UserRemoteDataSource.formatDate) ?? "-",
                    isPending: isPending
                )))
                remaining -= 1
                if remaining == 0 {
                    callback(.success(rankedMembers.sorted {
                        $0.rank != $1.rank ? $0.rank < $1.rank : ($0.item.name ?? "") < ($1.item.name ?? "")
                    }.map { $0.item }))
                }
            }

            for uid in uidList {
                usersReference.child(uid).observeSingleEvent(of: .value, with: { userSnapshot in
                    complete(uid, UserRemoteDataSource.resolveName(userSnapshot, uid: uid), userSnapshot.childSnapshot(forPath: "email").value as? String)
                }, withCancel: { _ in
                    complete(uid, uid, nil) // 이름을 못 읽어도 멤버 자체는 보여준다
                })
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    /// Users/{uid}에 등록된 이름. 등록된 이름이 없으면 nil을 넘긴다. (Android getUserName 대응)
    func getUserName(uid: String, callback: @escaping Callback<String?>) {
        callback(.loading)
        Database.database().reference(withPath: "Users").child(uid).child("name").observeSingleEvent(of: .value, with: { dataSnapshot in
            callback(.success(dataSnapshot.value as? String))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    // 멤버 정보 창에 보여줄 학과, 입학년도, 역할, 가입일. 없거나 읽지 못한 값은 nil이다. (Android getMemberInfo 대응)
    // 전화번호처럼 보여주지 않는 값까지 내려받지 않도록 Users/{uid} 전체 대신 필요한 항목만 읽는다.
    func getMemberInfo(uid: String, callback: @escaping Callback<MemberItem>) {
        guard let groupKey = groupKey, !groupKey.isEmpty, !uid.isEmpty else {
            callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
            return
        }
        let databaseReference = Database.database().reference()
        let userReference = databaseReference.child("Users").child(uid)
        let groupReference = databaseReference.child("Groups").child(groupKey)
        let references = [
            "department": userReference.child("department"),
            "userNumber": userReference.child("userNumber"),
            "authorUid": groupReference.child("authorUid"),
            "timestamp": groupReference.child("timestamp"),
            "joinTime": groupReference.child("joinTimes").child(uid)
        ]
        // 본인이 비공개로 바꾼 값은 읽지 않는다. 공개 여부를 확인하지 못해도 읽지 않는다
        let visibilityReferences = [
            "department": userReference.child(ProfileVisibility.departmentPublicKey),
            "userNumber": userReference.child(ProfileVisibility.userNumberPublicKey)
        ]
        let dispatchGroup = DispatchGroup()
        var values = [String: Any]()

        callback(.loading)
        for (name, reference) in references {
            let read = {
                reference.observeSingleEvent(of: .value, with: { snapshot in
                    values[name] = snapshot.value
                    dispatchGroup.leave()
                }, withCancel: { _ in
                    dispatchGroup.leave()
                })
            }

            dispatchGroup.enter()
            if let visibilityReference = visibilityReferences[name] {
                visibilityReference.observeSingleEvent(of: .value, with: { snapshot in
                    if snapshot.value as? Bool == false {
                        dispatchGroup.leave()
                    } else {
                        read()
                    }
                }, withCancel: { _ in
                    dispatchGroup.leave()
                })
            } else {
                read()
            }
        }
        dispatchGroup.notify(queue: .main) {
            let isAuthor = values["authorUid"] as? String == uid
            // 가입 시각을 기록하기 전에 만든 그룹이면 그룹을 만든 사람만 그룹 생성 시각으로 대신한다
            let joinTime = values["joinTime"] as? NSNumber ?? (isAuthor ? values["timestamp"] as? NSNumber : nil)

            callback(.success(MemberItem(
                uid: uid,
                name: nil,
                stuNum: UserRemoteDataSource.admissionYear(values["userNumber"]),
                dept: (values["department"] as? String)?.trimmingCharacters(in: .whitespaces),
                div: isAuthor ? "운영자" : nil,
                regDate: joinTime.map {
                    DateUtil.getDate(Date(timeIntervalSince1970: $0.doubleValue / 1000)).replacingOccurrences(of: "-", with: ".")
                }
            )))
        }
    }

    // 학번 전체는 보여주지 않고 입학년도만 쓴다 (예: 2021123456 → 21학번).
    // 연도로 시작하는 10자리가 아니면 입학년도를 알 수 없으므로 nil을 돌려준다.
    private static func admissionYear(_ userNumber: Any?) -> String? {
        let number = (userNumber as? String ?? (userNumber as? NSNumber)?.stringValue ?? "").trimmingCharacters(in: .whitespaces)

        guard number.range(of: "^(19|20)[0-9]{8}$", options: .regularExpression) != nil,
              let year = Int(number.prefix(4)), year <= Calendar(identifier: .gregorian).component(.year, from: Date()) else {
            return nil
        }
        return "\(number.dropFirst(2).prefix(2))학번"
    }

    private static func formatDate(_ timestamp: Int64) -> String {
        let dateFormatter = DateFormatter()

        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy.MM.dd HH:mm"
        return dateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000))
    }

    func approveMember(uid: String, callback: @escaping Callback<Bool>) {
        updatePendingMember(uid: uid, callback: callback) { groupKey in
            return [
                "Groups/\(groupKey)/members/\(uid)": true,
                "Groups/\(groupKey)/joinTimes/\(uid)": ServerValue.timestamp(),
                "UserGroupList/\(uid)/\(groupKey)": true
            ]
        }
    }

    // 신청할 때 늘어난 memberCount도 되돌린다
    func rejectMember(uid: String, callback: @escaping Callback<Bool>) {
        updatePendingMember(uid: uid, callback: callback) { groupKey in
            return [
                "Groups/\(groupKey)/members/\(uid)": NSNull(),
                "Groups/\(groupKey)/joinTimes/\(uid)": NSNull(),
                "Groups/\(groupKey)/memberCount": ServerValue.increment(-1),
                "UserGroupList/\(uid)/\(groupKey)": NSNull()
            ]
        }
    }

    /// 아직 승인 대기 중일 때만 반영한다. 그 사이 신청을 취소했거나 이미 처리했으면 그대로 둔다.
    private func updatePendingMember(uid: String, callback: @escaping Callback<Bool>, updates: @escaping (String) -> [String: Any]) {
        guard let groupKey = groupKey, !groupKey.isEmpty else {
            callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
            return
        }
        let databaseReference = Database.database().reference()

        callback(.loading)
        databaseReference.child("Groups/\(groupKey)/members/\(uid)").observeSingleEvent(of: .value, with: { dataSnapshot in
            guard let isJoined = dataSnapshot.value as? Bool, !isJoined else {
                callback(.failure(AppError(message: "이미 처리되었거나 취소된 신청입니다.")))
                return
            }
            databaseReference.updateChildValues(updates(groupKey)) { error, _ in
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(true))
                }
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    /// 그룹 멤버 목록 (Groups/{key}/members 기반, 페이징).
    /// members의 값이 false면 가입 신청중이므로 멤버가 아니다.
    func getUserList(limit: Int, callback: @escaping Callback<[(key: String, value: MemberItem)]>) {
        guard let groupKey = groupKey else {
            callback(.success([]))
            return
        }
        let databaseReference = Database.database().reference(withPath: "Groups")
        var query: DatabaseQuery = databaseReference.child(groupKey).child("members").queryOrderedByKey().queryLimited(toLast: UInt(limit))

        if let lastKey = lastKey {
            query = query.queryEnding(beforeValue: lastKey)
        }
        callback(.loading)
        query.observeSingleEvent(of: .value, with: { [weak self] dataSnapshot in
            var newLastKey: String? = nil
            var uidList = [String]()

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if newLastKey == nil {
                    newLastKey = snapshot.key // 이 페이지에서 가장 앞선 키 - 다음 페이지는 이 키 앞을 읽는다
                }
                if snapshot.value as? Bool == true {
                    uidList.insert(snapshot.key, at: 0)
                }
            }
            guard let self = self else {
                return
            }
            self.isStopRequestMore = Int(dataSnapshot.childrenCount) < limit
            self.lastKey = newLastKey // 다음 페이지 요청을 위해 키 업데이트
            // 한 페이지가 모두 신청중이면 보여줄 멤버가 나오거나 끝에 닿을 때까지 이어서 읽는다
            if uidList.isEmpty && !self.isStopRequestMore {
                self.getUserList(limit: limit, callback: callback)
            } else {
                self.fetchMemberNames(uidList: uidList, callback: callback)
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    /// uid만으로는 화면에 이름을 못 쓰므로 Users/{uid}를 하나씩 읽어 채운다.
    /// 모든 조회가 끝나야 목록 순서가 보장되므로 남은 개수를 세어 마지막에 한 번만 콜백한다.
    private func fetchMemberNames(uidList: [String], callback: @escaping Callback<[(key: String, value: MemberItem)]>) {
        guard !uidList.isEmpty else {
            callback(.success([]))
            return
        }
        let usersReference = Database.database().reference(withPath: "Users")
        var memberItems = [MemberItem?](repeating: nil, count: uidList.count)
        var remaining = uidList.count
        let complete: (Int, String) -> Void = { index, name in
            memberItems[index] = MemberItem(uid: uidList[index], name: name)
            remaining -= 1
            if remaining == 0 {
                var memberItemList = [(key: String, value: MemberItem)]()

                for (index, uid) in uidList.enumerated() {
                    if let memberItem = memberItems[index] {
                        memberItemList.append((key: uid, value: memberItem))
                    }
                }
                callback(.success(memberItemList))
            }
        }

        for (index, uid) in uidList.enumerated() {
            usersReference.child(uid).observeSingleEvent(of: .value, with: { dataSnapshot in
                complete(index, UserRemoteDataSource.resolveName(dataSnapshot, uid: uid))
            }, withCancel: { _ in
                complete(index, uid) // 이름을 못 읽어도 멤버 자체는 보여준다
            })
        }
    }

    /// Users/{uid}에 저장된 이름. 클라이언트마다 저장 포맷이 달라(iOS는 name을 넣고, 구버전 안드로이드는
    /// FirebaseUser를 통째로 넣어 name이 없다) 이메일 아이디 → uid 순으로 물러난다.
    static func resolveName(_ dataSnapshot: DataSnapshot, uid: String) -> String {
        if let name = dataSnapshot.childSnapshot(forPath: "name").value as? String, !name.isEmpty {
            return name
        }
        if let email = dataSnapshot.childSnapshot(forPath: "email").value as? String, let index = email.firstIndex(of: "@") {
            return String(email[email.startIndex..<index])
        }
        return uid
    }
}
