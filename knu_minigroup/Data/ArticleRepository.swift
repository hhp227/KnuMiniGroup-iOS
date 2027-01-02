//
//  ArticleRepository.swift
//  knu_minigroup
//
//  Android의 data.ArticleRepository 대응 — RemoteDataSource로 위임하는 얇은 계층
//

import Foundation

class ArticleRepository {
    private let articleRemoteDataSource: ArticleRemoteDataSource

    /// 그룹 하나에 묶이지 않는 조회(getRecentArticleList) 전용. 나머지 메서드는 그룹을 지정해 만든 객체로 호출해야 한다.
    convenience init() {
        self.init(groupId: "", key: "")
    }

    init(groupId: String, key: String) {
        self.articleRemoteDataSource = ArticleRemoteDataSource(groupId: groupId, groupKey: key)
    }

    var isStopRequestMore: Bool {
        return articleRemoteDataSource.isStopRequestMore
    }

    func setLastKey(_ lastKey: String?) {
        articleRemoteDataSource.setLastKey(lastKey)
    }

    func getArticleList(cookie: String?, limit: Int, callback: @escaping Callback<[(key: String, value: ArticleItem)]>) {
        articleRemoteDataSource.getArticleList(cookie: cookie, limit: limit, callback: callback)
    }

    func getRecentArticleList(groupItemList: [(key: String, value: GroupItem)], limit: Int, callback: @escaping Callback<[RecentArticleItem]>) {
        articleRemoteDataSource.getRecentArticleList(groupItemList: groupItemList, limit: limit, callback: callback)
    }

    func getArticleData(articleKey: String, callback: @escaping Callback<ArticleItem>) {
        articleRemoteDataSource.getArticleData(articleKey: articleKey, callback: callback)
    }

    func addArticle(user: User, title: String, content: String?, imageList: [String], youTubeItem: YouTubeItem?, pollItem: PollItem?, callback: @escaping Callback<String?>) {
        articleRemoteDataSource.addArticle(user: user, title: title, content: content, imageList: imageList, youTubeItem: youTubeItem, pollItem: pollItem, callback: callback)
    }

    func setArticle(articleKey: String, title: String, content: String?, imageList: [String], youTubeItem: YouTubeItem?, pollItem: PollItem?, callback: @escaping Callback<ArticleItem?>) {
        articleRemoteDataSource.setArticle(articleKey: articleKey, title: title, content: content, imageList: imageList, youTubeItem: youTubeItem, pollItem: pollItem, callback: callback)
    }

    func removeArticle(articleKey: String, callback: @escaping Callback<Bool>) {
        articleRemoteDataSource.removeArticle(articleKey: articleKey, callback: callback)
    }

    func observePoll(articleKey: String, callback: @escaping Callback<PollItem?>) {
        articleRemoteDataSource.observePoll(articleKey: articleKey, callback: callback)
    }

    func removePollObserver() {
        articleRemoteDataSource.removePollObserver()
    }

    func vote(articleKey: String, uid: String, pollCreatedAt: Int64, optionIndex: Int?, callback: @escaping Callback<Int?>) {
        articleRemoteDataSource.vote(articleKey: articleKey, uid: uid, pollCreatedAt: pollCreatedAt, optionIndex: optionIndex, callback: callback)
    }

    func addArticleImage(cookie: String?, imageData: Data, callback: @escaping Callback<String>) {
        articleRemoteDataSource.addArticleImage(cookie: cookie, imageData: imageData, callback: callback)
    }
}
