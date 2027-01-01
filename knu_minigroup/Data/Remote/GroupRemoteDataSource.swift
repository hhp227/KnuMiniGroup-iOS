//
//  GroupRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.GroupRemoteDataSource 대응 (Firebase Database + Storage)
//  LMS 서버는 폐쇄됨 — 커버 업로드와 소모임 수정은 Firebase로 처리한다
//

import Foundation
import FirebaseDatabase
import FirebaseStorage

class GroupRemoteDataSource {
    // 가입한 그룹이 없을 때 첫 화면에 띄우는 인기 모임 개수 (Android POPULAR_GROUP_LIMIT 대응)
    private static let popularGroupLimit = 10

    private var lastKey: String? = nil // 마지막으로 가져온 데이터의 키

    private(set) var isStopRequestMore = false

    func setLastKey(_ lastKey: String?) {
        self.lastKey = lastKey
        if lastKey == nil {
            isStopRequestMore = false // 새로고침 시 페이징 재개
        }
    }

    func getJoinedGroupList(user: User, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        guard let uid = user.uid else {
            callback(.success([]))
            return
        }
        let databaseReference = Database.database().reference(withPath: "UserGroupList")
        let query = databaseReference.child(uid).queryOrderedByValue().queryEqual(toValue: true)

        callback(.loading)
        fetchDataTaskFromFirebase(query: query, callback: callback)
    }

    // uid가 가입중이거나(true) 가입신청중인(false) 그룹은 목록에서 제외
    func getNotJoinedGroupList(uid: String?, limit: Int, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        let databaseReference = Database.database().reference(withPath: "Groups")
        var query: DatabaseQuery = databaseReference.queryOrderedByKey().queryLimited(toFirst: UInt(limit))

        if let lastKey = lastKey {
            query = query.queryStarting(afterValue: lastKey)
        }
        callback(.loading)
        query.observeSingleEvent(of: .value, with: { [weak self] dataSnapshot in
            var newLastKey: String? = nil
            var groupItemList = [(key: String, value: GroupItem)]()
            var childIndex = 0

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                // 가입 그룹이 필터링되면 목록 개수로는 마지막 child를 못 찾으므로 원본 인덱스로 판별
                if childIndex == Int(dataSnapshot.childrenCount) - 1 {
                    newLastKey = snapshot.key // 마지막 키 저장
                }
                childIndex += 1
                if let value = GroupItem(dictionary: snapshot.value as? [String: Any]), uid == nil || value.members?[uid!] == nil {
                    groupItemList.append((snapshot.key, value))
                }
            }
            if newLastKey == nil {
                self?.isStopRequestMore = true
            }
            self?.lastKey = newLastKey // 다음 페이지 요청을 위해 키 업데이트
            callback(.success(groupItemList))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    func getJoinRequestGroupList(user: User, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        guard let uid = user.uid else {
            callback(.success([]))
            return
        }
        let databaseReference = Database.database().reference(withPath: "UserGroupList")
        let query = databaseReference.child(uid).queryOrderedByValue().queryEqual(toValue: false)

        fetchDataTaskFromFirebase(query: query, callback: callback)
    }

    /// LMS 서버가 닫혀 인기 소모임 목록을 긁어올 수 없으므로 Firebase의 그룹 중 회원수가 많은 순으로 채운다.
    /// 가입한 그룹이 하나도 없을 때 첫 화면에 노출되는 목록이다 (MainViewModel 참고).
    /// - Parameter cookie: LMS 시절 인증 쿠키. Firebase만 쓰므로 사용하지 않지만 상위 계층 계약은 그대로 둔다.
    func getPopularGroupList(cookie: String?, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        let databaseReference = Database.database().reference(withPath: "Groups")
        let query = databaseReference.queryOrdered(byChild: "memberCount").queryLimited(toLast: UInt(Self.popularGroupLimit))

        callback(.loading)
        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            var popularItemList = [(key: String, value: GroupItem)]()

            // 정렬 결과는 오름차순으로 오므로 앞쪽에 넣어 회원수가 많은 순으로 뒤집는다.
            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if let value = GroupItem(dictionary: snapshot.value as? [String: Any]) {
                    popularItemList.insert((snapshot.key, value), at: 0)
                }
            }
            callback(.success(popularItemList))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    /// 가입한 그룹이 있을 때 메인화면에 추천하는 모임. 인기 모임과 같은 기준이지만 이미 가입했거나 신청중인 그룹은 뺀다.
    /// 빠질 그룹 수만큼 더 읽어 추천이 모자라지 않게 한다.
    func getRecommendedGroupList(user: User, joinedCount: Int, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        guard let uid = user.uid else {
            callback(.success([]))
            return
        }
        let databaseReference = Database.database().reference(withPath: "Groups")
        let query = databaseReference.queryOrdered(byChild: "memberCount").queryLimited(toLast: UInt(Self.popularGroupLimit + joinedCount))

        callback(.loading)
        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            var groupItemList = [(key: String, value: GroupItem)]()

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if let value = GroupItem(dictionary: snapshot.value as? [String: Any]), value.members?[uid] == nil {
                    groupItemList.insert((snapshot.key, value), at: 0)
                }
            }
            callback(.success(Array(groupItemList.prefix(Self.popularGroupLimit))))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    // 소모임 설정의 모임정보 (Android getGroup 대응)
    func getGroup(groupKey: String, callback: @escaping Callback<GroupItem>) {
        guard !groupKey.isEmpty else {
            callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
            return
        }
        callback(.loading)
        Database.database().reference(withPath: "Groups").child(groupKey).observeSingleEvent(of: .value, with: { dataSnapshot in
            if let groupItem = GroupItem(dictionary: dataSnapshot.value as? [String: Any]) {
                callback(.success(groupItem))
            } else {
                callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    func addGroup(user: User, groupName: String, description: String, imageData: Data?, type: String, callback: @escaping Callback<(key: String, value: GroupItem)>) {
        callback(.loading)
        if let imageData = imageData {
            uploadGroupImage(imageData: imageData, callback: callback) { [weak self] imageUrl in
                self?.insertGroupToFirebase(user: user, groupName: groupName, description: description, imageUrl: imageUrl, type: type, callback: callback)
            }
        } else {
            insertGroupToFirebase(user: user, groupName: groupName, description: description, imageUrl: nil, type: type, callback: callback)
        }
    }

    /// 그룹 생성과 소모임 수정이 함께 쓰는 커버 업로드. 성공하면 다운로드 URL을 넘긴다.
    private func uploadGroupImage<T>(imageData: Data, callback: @escaping Callback<T>, onUploaded: @escaping (String) -> Void) {
        let storageReference = Storage.storage()
            .reference(withPath: "group_images")
            .child(UUID().uuidString.replacingOccurrences(of: "-", with: "") + ".jpg")

        storageReference.putData(imageData, metadata: nil) { _, error in
            if let error = error {
                DispatchQueue.main.async { callback(.failure(error)) }
                return
            }
            storageReference.downloadURL { url, error in
                DispatchQueue.main.async {
                    if let url = url {
                        onUploaded(url.absoluteString)
                    } else {
                        callback(.failure(error ?? AppError(message: "이미지 업로드에 실패했습니다.")))
                    }
                }
            }
        }
    }

    private func insertGroupToFirebase(user: User, groupName: String, description: String, imageUrl: String?, type: String, callback: @escaping Callback<(key: String, value: GroupItem)>) {
        let databaseReference = Database.database().reference()

        guard let uid = user.uid, let key = databaseReference.childByAutoId().key else {
            callback(.failure(AppError(message: "그룹 생성에 실패했습니다.")))
            return
        }
        var members = [String: Bool]()
        var groupItem = GroupItem()
        var childUpdates = [String: Any]()

        members[uid] = true
        groupItem.id = key
        groupItem.timestamp = Int64(Date().timeIntervalSince1970 * 1000)
        groupItem.author = user.name
        groupItem.authorUid = uid
        // 커버가 없으면 nil로 두고 표시 단계의 placeholder에 맡긴다 (LMS 기본 이미지 URL은 서버가 닫혀 로드되지 않는다)
        groupItem.image = imageUrl
        groupItem.name = groupName
        groupItem.groupDescription = description
        groupItem.joinType = type
        groupItem.members = members
        groupItem.joinTimes = [uid: groupItem.timestamp]
        groupItem.memberCount = members.count
        childUpdates["Groups/" + key] = groupItem.dictionary
        childUpdates["UserGroupList/" + uid + "/" + key] = true
        databaseReference.updateChildValues(childUpdates)
        callback(.success((key, groupItem)))
    }

    /// LMS 서버가 닫혀 소모임 수정 엔드포인트를 쓸 수 없으므로 Firebase에 바로 반영한다.
    /// 커버를 새로 골랐으면 Storage에 올린 뒤 그 URL까지 함께 갱신한다. (Android setGroup과 동일)
    func setGroup(cookie: String?, groupKey: String, groupId: String, groupName: String, description: String, joinType: String, imageData: Data?, callback: @escaping Callback<GroupItem>) {
        var groupItem = GroupItem()

        groupItem.id = groupId
        groupItem.name = groupName
        groupItem.groupDescription = description
        groupItem.joinType = joinType
        callback(.loading)
        if let imageData = imageData {
            uploadGroupImage(imageData: imageData, callback: callback) { [weak self] imageUrl in
                groupItem.image = imageUrl
                self?.updateGroupDataToFirebase(groupKey: groupKey, newGroupItem: groupItem, callback: callback)
            }
        } else {
            updateGroupDataToFirebase(groupKey: groupKey, newGroupItem: groupItem, callback: callback)
        }
    }

    /// 폐쇄/탈퇴. 콜백을 받은 화면이 곧바로 목록을 다시 읽으므로, 삭제가 서버에 반영된 뒤에 성공을 알린다.
    func removeGroup(user: User, isAdmin: Bool, key: String, callback: @escaping Callback<Bool>) {
        guard let uid = user.uid else {
            callback(.failure(AppError(message: "로그인 정보를 찾을 수 없습니다.")))
            return
        }
        callback(.loading)
        Database.database().reference(withPath: "Groups").child(key).observeSingleEvent(of: .value, with: { [weak self] groupSnapshot in
            if isAdmin {
                self?.closeGroup(uid: uid, key: key, groupSnapshot: groupSnapshot, callback: callback)
            } else {
                self?.leaveGroup(uid: uid, key: key, groupSnapshot: groupSnapshot, callback: callback)
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    private func closeGroup(uid: String, key: String, groupSnapshot: DataSnapshot, callback: @escaping Callback<Bool>) {
        let databaseReference = Database.database().reference()

        databaseReference.child("Articles").child(key).observeSingleEvent(of: .value, with: { dataSnapshot in
            let groupImage = GroupItem(dictionary: groupSnapshot.value as? [String: Any])?.image
            var articleImageList = [String]()
            var childUpdates: [String: Any] = [
                "Groups/\(key)": NSNull(),
                "Articles/\(key)": NSNull(),
                "UserGroupList/\(uid)/\(key)": NSNull()
            ]

            for case let snapshot as DataSnapshot in groupSnapshot.childSnapshot(forPath: "members").children {
                childUpdates["UserGroupList/\(snapshot.key)/\(key)"] = NSNull()
            }
            for case let snapshot as DataSnapshot in dataSnapshot.children {
                childUpdates["Replys/\(snapshot.key)"] = NSNull()
                if let images = ArticleItem(dictionary: snapshot.value as? [String: Any])?.images {
                    articleImageList.append(contentsOf: images)
                }
            }
            databaseReference.updateChildValues(childUpdates) { error, _ in
                if let error = error {
                    callback(.failure(error))
                } else {
                    // 글과 그룹이 사라졌으니 참조를 잃은 이미지도 함께 정리한다.
                    StorageCleaner.delete(articleImageList)
                    StorageCleaner.delete(groupImage)
                    databaseReference.child("Schedules").child(key).removeValue()
                    databaseReference.child("Messages").child("reads").child(key).removeValue()
                    callback(.success(true))
                }
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    private func leaveGroup(uid: String, key: String, groupSnapshot: DataSnapshot, callback: @escaping Callback<Bool>) {
        var childUpdates: [String: Any] = ["UserGroupList/\(uid)/\(key)": NSNull()]

        // 그룹을 통째로 다시 쓰지 않고 내 항목만 지워 다른 멤버의 기록을 건드리지 않는다
        if let members = GroupItem(dictionary: groupSnapshot.value as? [String: Any])?.members, members[uid] != nil {
            childUpdates["Groups/\(key)/members/\(uid)"] = NSNull()
            childUpdates["Groups/\(key)/joinTimes/\(uid)"] = NSNull()
            childUpdates["Groups/\(key)/memberCount"] = members.count - 1
        }
        Database.database().reference().updateChildValues(childUpdates) { error, _ in
            if let error = error {
                callback(.failure(error))
            } else {
                callback(.success(true))
            }
        }
    }

    // UserGroupList 쿼리 결과의 각 키로 Groups를 조회하여 목록 구성 (Android의 fetchDataTaskFromFirebase 대응)
    /// 내 그룹 키를 읽은 뒤 그룹 정보를 하나씩 조회하고, 모든 조회가 끝나면 한 번만 콜백한다.
    /// 응답이 도착한 순서와 무관하게 키 순서를 유지하고, 이미 삭제된 그룹은 건너뛴다. 하나도 읽지 못했을 때만 실패로 처리한다.
    private func fetchDataTaskFromFirebase(query: DatabaseQuery, callback: @escaping Callback<[(key: String, value: GroupItem)]>) {
        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            let keyList = dataSnapshot.children.compactMap { ($0 as? DataSnapshot)?.key }

            guard !keyList.isEmpty else {
                callback(.success([]))
                return
            }
            let groupsReference = Database.database().reference(withPath: "Groups")
            var groupItemMap = [String: GroupItem]()
            var remaining = keyList.count
            var lastError: Error?
            let complete: () -> Void = {
                remaining -= 1
                guard remaining == 0 else {
                    return
                }
                if groupItemMap.isEmpty, let error = lastError {
                    callback(.failure(error))
                } else {
                    var groupItemList = [(key: String, value: GroupItem)]()

                    for key in keyList {
                        if let value = groupItemMap[key] {
                            groupItemList.append((key, value))
                        }
                    }
                    callback(.success(groupItemList))
                }
            }

            for key in keyList {
                groupsReference.child(key).observeSingleEvent(of: .value, with: { groupSnapshot in
                    groupItemMap[key] = GroupItem(dictionary: groupSnapshot.value as? [String: Any])
                    complete()
                }, withCancel: { error in
                    lastError = error
                    complete()
                })
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    private func updateGroupDataToFirebase(groupKey: String, newGroupItem: GroupItem, callback: @escaping Callback<GroupItem>) {
        let databaseReference = Database.database().reference(withPath: "Groups")
        let query = databaseReference.child(groupKey)
        var newGroupItem = newGroupItem

        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            if let groupItem = GroupItem(dictionary: dataSnapshot.value as? [String: Any]) {
                // 커버는 매번 새 UUID 파일로 올라가므로, 교체된 경우 이전 파일을 지워야 고아가 남지 않는다.
                let oldImage = groupItem.image
                let newImage = newGroupItem.image

                // 그 사이 일어난 가입/탈퇴를 되돌리지 않도록 바뀐 항목만 갱신한다
                var childUpdates = [String: Any]()

                childUpdates["name"] = newGroupItem.name
                childUpdates["description"] = newGroupItem.groupDescription
                childUpdates["joinType"] = newGroupItem.joinType
                // 커버를 새로 고른 경우에만 교체하고, 아니면 기존 이미지를 유지한다
                if let imageUrl = newImage {
                    childUpdates["image"] = imageUrl
                } else {
                    newGroupItem.image = oldImage
                }
                query.updateChildValues(childUpdates) { error, _ in
                    // 갱신이 반영된 뒤에만 이전 커버를 정리한다.
                    if error == nil, let newImage = newImage, newImage != oldImage {
                        StorageCleaner.delete(oldImage)
                    }
                }
            }
            callback(.success(newGroupItem))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }
}
