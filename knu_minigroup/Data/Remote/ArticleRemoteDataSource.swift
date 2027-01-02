//
//  ArticleRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.ArticleRemoteDataSource 대응 (Firebase Database + Storage)
//

import Foundation
import FirebaseAuth
import FirebaseDatabase
import FirebaseStorage

class ArticleRemoteDataSource {
    private let groupId: String

    private let groupKey: String

    private var lastKey: String? = nil // 마지막으로 가져온 데이터의 키

    private(set) var isStopRequestMore = false

    private var pollReference: DatabaseReference?

    private var pollHandle: DatabaseHandle?

    init(groupId: String, groupKey: String) {
        self.groupId = groupId
        self.groupKey = groupKey
    }

    func setLastKey(_ lastKey: String?) {
        self.lastKey = lastKey
        if lastKey == nil {
            isStopRequestMore = false // 새로고침 시 페이징 재개
        }
    }

    func getArticleList(cookie: String?, limit: Int, callback: @escaping Callback<[(key: String, value: ArticleItem)]>) {
        let databaseReference = Database.database().reference(withPath: "Articles")
        var query: DatabaseQuery = databaseReference.child(groupKey).queryOrderedByKey().queryLimited(toLast: UInt(limit))

        if let lastKey = lastKey {
            query = query.queryEnding(beforeValue: lastKey)
        }
        callback(.loading)
        query.observeSingleEvent(of: .value, with: { [weak self] dataSnapshot in
            var newLastKey: String? = nil
            var articleItemList = [(key: String, value: ArticleItem)]()

            for case let snapshot as DataSnapshot in dataSnapshot.children {
                if articleItemList.isEmpty {
                    newLastKey = snapshot.key // 마지막 키 저장
                }
                if let value = ArticleItem(dictionary: snapshot.value as? [String: Any]) {
                    articleItemList.insert((snapshot.key, value), at: 0)
                }
            }
            if newLastKey == nil {
                self?.isStopRequestMore = true
            }
            self?.lastKey = newLastKey // 다음 페이지 요청을 위해 키 업데이트
            ArticleRemoteDataSource.fetchReplyCounts(articleKeys: articleItemList.map { $0.key }) { replyCounts in
                for index in articleItemList.indices {
                    articleItemList[index].value.replyCount = replyCounts[articleItemList[index].key]
                }
                callback(.success(articleItemList))
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    /// 가입한 그룹들의 최근 글을 모아 최신순으로 limit개만 돌려준다.
    /// 최신 글이 한 그룹에 몰려 있을 수 있으므로 그룹마다 limit개씩 읽는다.
    /// 모든 그룹의 조회가 끝난 뒤 한 번만 콜백하고, 일부 그룹만 실패하면 읽은 만큼 보여준다.
    func getRecentArticleList(groupItemList: [(key: String, value: GroupItem)], limit: Int, callback: @escaping Callback<[RecentArticleItem]>) {
        callback(.loading)
        guard !groupItemList.isEmpty else {
            callback(.success([]))
            return
        }
        let articlesReference = Database.database().reference(withPath: "Articles")
        var recentArticleItemList = [RecentArticleItem]()
        var remaining = groupItemList.count
        var failedCount = 0
        let complete: (Error?) -> Void = { error in
            remaining -= 1
            if error != nil {
                failedCount += 1
            }
            guard remaining == 0 else {
                return
            }
            if failedCount == groupItemList.count, let error = error {
                callback(.failure(error))
            } else {
                // 댓글 수는 화면에 보일 글만 센다
                var latestItemList = Array(recentArticleItemList.sorted { $0.article.timestamp > $1.article.timestamp }.prefix(limit))

                ArticleRemoteDataSource.fetchReplyCounts(articleKeys: latestItemList.map { $0.articleKey }) { replyCounts in
                    for index in latestItemList.indices {
                        latestItemList[index].article.replyCount = replyCounts[latestItemList[index].articleKey]
                    }
                    callback(.success(latestItemList))
                }
            }
        }

        for group in groupItemList {
            articlesReference.child(group.key).queryOrderedByKey().queryLimited(toLast: UInt(limit)).observeSingleEvent(of: .value, with: { dataSnapshot in
                for case let snapshot as DataSnapshot in dataSnapshot.children {
                    if let value = ArticleItem(dictionary: snapshot.value as? [String: Any]) {
                        recentArticleItemList.append(RecentArticleItem(groupKey: group.key, group: group.value, articleKey: snapshot.key, article: value))
                    }
                }
                complete(nil)
            }, withCancel: { error in
                complete(error)
            })
        }
    }

    /// 댓글 수는 Articles에 저장되지 않으므로 Replys/{articleKey}의 자식 수로 센다.
    /// 모든 글의 조회가 끝난 뒤 한 번만 completion을 부르고, 조회에 실패한 글은 결과에서 빠진다.
    private static func fetchReplyCounts(articleKeys: [String], completion: @escaping ([String: String]) -> Void) {
        if !articleKeys.isEmpty {
            let replysReference = Database.database().reference(withPath: "Replys")
            var replyCounts = [String: String]()
            var remaining = articleKeys.count
            let complete: () -> Void = {
                remaining -= 1
                if remaining == 0 {
                    completion(replyCounts)
                }
            }

            for key in articleKeys {
                replysReference.child(key).observeSingleEvent(of: .value, with: { dataSnapshot in
                    replyCounts[key] = String(dataSnapshot.childrenCount)
                    complete()
                }, withCancel: { _ in
                    complete()
                })
            }
        } else {
            completion([:])
        }
    }

    func getArticleData(articleKey: String, callback: @escaping Callback<ArticleItem>) {
        let databaseReference = Database.database().reference(withPath: "Articles")

        callback(.loading)
        databaseReference.child(groupKey).child(articleKey).observeSingleEvent(of: .value, with: { dataSnapshot in
            if let value = ArticleItem(dictionary: dataSnapshot.value as? [String: Any]) {
                callback(.success(value))
            } else {
                callback(.failure(AppError(message: "삭제된 게시글입니다.")))
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    func addArticle(user: User, title: String, content: String?, imageList: [String], youTubeItem: YouTubeItem?, pollItem: PollItem?, callback: @escaping Callback<String?>) {
        let databaseReference = Database.database().reference(withPath: "Articles")
        let article = databaseReference.child(groupKey).childByAutoId()
        var map = [String: Any]()

        map["uid"] = user.uid
        map["name"] = user.name
        map["title"] = title
        map["timestamp"] = Int64(Date().timeIntervalSince1970 * 1000)
        map["content"] = (content?.isEmpty ?? true) ? nil : content
        map["images"] = imageList
        map["youtube"] = youTubeItem?.dictionary
        map["poll"] = pollItem?.dictionary
        article.setValue(map)
        callback(.success(article.key))
    }

    func setArticle(articleKey: String, title: String, content: String?, imageList: [String], youTubeItem: YouTubeItem?, pollItem: PollItem?, callback: @escaping Callback<ArticleItem?>) {
        let databaseReference = Database.database().reference(withPath: "Articles")
        let query = databaseReference.child(groupKey).child(articleKey)

        query.observeSingleEvent(of: .value, with: { dataSnapshot in
            if var articleItem = ArticleItem(dictionary: dataSnapshot.value as? [String: Any]) {
                // 덮어쓰기 전에 기존 목록을 떠둔다. 수정 화면에서 빠진 이미지는 이 차집합으로만 알 수 있다.
                let oldImageList = articleItem.images
                let oldPollItem = articleItem.poll
                let isSamePoll = oldPollItem != nil && oldPollItem?.createdAt == pollItem?.createdAt
                let isPollChanged: Bool

                if let oldPollItem = oldPollItem, let pollItem = pollItem, isSamePoll {
                    isPollChanged = !oldPollItem.hasSameContent(as: pollItem)
                } else {
                    isPollChanged = oldPollItem != nil || pollItem != nil
                }
                // 수정하는 동안 누군가 투표했을 수 있다
                if isSamePoll, isPollChanged, (oldPollItem?.totalVoteCount ?? 0) > 0 {
                    callback(.failure(AppError(message: "이미 투표한 사람이 있어 투표를 수정할 수 없습니다.")))
                    return
                }

                articleItem.title = title
                articleItem.content = (content?.isEmpty ?? true) ? nil : content
                articleItem.images = imageList
                articleItem.youtube = youTubeItem
                var updates: [String: Any] = [
                    "title": title,
                    "content": articleItem.content ?? NSNull(),
                    "images": imageList.isEmpty ? NSNull() : imageList,
                    "youtube": youTubeItem?.dictionary ?? NSNull()
                ]

                // 글 전체를 덮어쓰면 그 사이에 들어온 투표가 사라지므로, 투표는 바뀌었을 때만 쓴다
                if isPollChanged {
                    articleItem.poll = pollItem
                    updates["poll"] = pollItem?.dictionary ?? NSNull()
                }
                query.updateChildValues(updates) { error, _ in
                    // 수정이 실제로 반영된 뒤에 지워야 실패 시 파일만 날아가는 일이 없다.
                    if error == nil {
                        StorageCleaner.deleteRemoved(oldUrls: oldImageList, newUrls: imageList)
                    }
                }
                callback(.success(articleItem))
            } else {
                callback(.success(nil))
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    func removeArticle(articleKey: String, callback: @escaping Callback<Bool>) {
        let articlesReference = Database.database().reference(withPath: "Articles")
        let replysReference = Database.database().reference(withPath: "Replys")
        let articleReference = articlesReference.child(groupKey).child(articleKey)
        let removeArticleData = {
            articleReference.removeValue()
            replysReference.child(articleKey).removeValue()
            callback(.success(true))
        }

        callback(.loading)

        // 글을 지우고 나면 이미지 목록을 알 수 없으므로 먼저 읽어둔다.
        articleReference.observeSingleEvent(of: .value, with: { dataSnapshot in
            let articleItem = ArticleItem(dictionary: dataSnapshot.value as? [String: Any])

            removeArticleData()
            StorageCleaner.delete(articleItem?.images)
        }, withCancel: { _ in
            // 이미지 목록을 못 읽어도 글 삭제 자체는 진행한다.
            removeArticleData()
        })
    }

    // 글에 첨부된 투표를 실시간으로 받는다. 투표가 없거나 지워지면 nil을 넘긴다
    func observePoll(articleKey: String, callback: @escaping Callback<PollItem?>) {
        let reference = Database.database().reference(withPath: "Articles").child(groupKey).child(articleKey).child("poll")

        removePollObserver()
        pollReference = reference
        pollHandle = reference.observe(.value, with: { dataSnapshot in
            callback(.success(PollItem(dictionary: dataSnapshot.value as? [String: Any])))
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    func removePollObserver() {
        if let pollHandle = pollHandle {
            pollReference?.removeObserver(withHandle: pollHandle)
        }
        pollHandle = nil
    }

    // 가입이 승인된 그룹원(members 값이 true)만 투표할 수 있다. optionIndex가 nil이면 투표를 취소한다
    func vote(articleKey: String, uid: String, pollCreatedAt: Int64, optionIndex: Int?, callback: @escaping Callback<Int?>) {
        let databaseReference = Database.database().reference()
        let pollReference = databaseReference.child("Articles").child(groupKey).child(articleKey).child("poll")

        databaseReference.child("Groups").child(groupKey).child("members").child(uid).observeSingleEvent(of: .value, with: { dataSnapshot in
            guard dataSnapshot.value as? Bool == true else {
                callback(.failure(AppError(message: "그룹원만 투표할 수 있습니다.")))
                return
            }
            Self.runVoteTransaction(pollReference: pollReference, uid: uid, pollCreatedAt: pollCreatedAt, optionIndex: optionIndex) { error in
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(optionIndex))
                }
            }
        }, withCancel: { error in
            callback(.failure(error))
        })
    }

    // 그 사이 글이나 투표가 지워졌으면 votes만 남은 글이 생기지 않도록 트랜잭션으로 확인하고 쓴다.
    private static func runVoteTransaction(pollReference: DatabaseReference, uid: String, pollCreatedAt: Int64, optionIndex: Int?, completion: @escaping (Error?) -> Void) {
        pollReference.runTransactionBlock({ currentData in
            // 서버 값을 받기 전에는 빈 값으로 불리므로 그대로 돌려주면 실제 값으로 다시 불린다
            guard var poll = currentData.value as? [String: Any] else {
                return TransactionResult.success(withValue: currentData)
            }
            guard let pollItem = PollItem(dictionary: poll), pollItem.createdAt == pollCreatedAt, (optionIndex ?? 0) < pollItem.options.count else {
                return TransactionResult.abort()
            }
            var votes = poll["votes"] as? [String: Any] ?? [:]

            votes[uid] = optionIndex
            poll["votes"] = votes
            currentData.value = poll
            return TransactionResult.success(withValue: currentData)
        }, andCompletionBlock: { error, isCommitted, snapshot in
            if let error = error {
                completion(error)
            } else if !isCommitted || snapshot?.exists() != true {
                completion(AppError(message: "투표가 수정되었거나 삭제되었습니다."))
            } else {
                completion(nil)
            }
        })
    }

    /// LMS 서버가 닫혀 이미지 업로드 엔드포인트를 쓸 수 없으므로 Firebase Storage에 올리고 다운로드 URL을 돌려준다.
    /// 상위 계층은 URL 문자열만 받으므로 기존 계약은 그대로다. (Android ArticleRemoteDataSource와 동일)
    /// - Parameter cookie: 로그인 시 저장해둔 Firebase uid
    func addArticleImage(cookie: String?, imageData: Data, callback: @escaping Callback<String>) {
        let storageReference = Storage.storage()
            .reference(withPath: "article_images")
            .child(Self.resolveUid(cookie))
            .child("\(Int64(Date().timeIntervalSince1970 * 1000)).jpg")

        callback(.loading)
        storageReference.putData(imageData, metadata: nil) { _, error in
            if let error = error {
                callback(.failure(error))
                return
            }
            storageReference.downloadURL { url, error in
                DispatchQueue.main.async {
                    if let url = url {
                        callback(.success(url.absoluteString))
                    } else {
                        callback(.failure(error ?? AppError(message: "이미지 업로드에 실패했습니다.")))
                    }
                }
            }
        }
    }

    /// 저장 경로를 유저별로 나누기 위한 uid. 값이 없으면 현재 로그인 세션에서 채운다.
    static func resolveUid(_ cookie: String?) -> String {
        if let cookie = cookie, !cookie.isEmpty {
            return cookie
        }
        return Auth.auth().currentUser?.uid ?? "anonymous"
    }
}
