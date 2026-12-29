//
//  Tab1ViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.Tab1ViewModel 대응 — 소모임 게시판 (페이징)
//

import Foundation
import Combine

class Tab1ViewModel {
    private static let LIMIT = 10

    private static let maxShareContentLength = 100

    @Published private(set) var isLoading = false

    @Published private(set) var articleItemList = [(key: String, value: ArticleItem)]()

    @Published private(set) var message: String?

    private(set) var hasRequestMore = true

    // 새로고침이 겹치면 늦게 도착한 이전 응답은 버린다
    private var requestId = 0

    // 승인 없이 가입하는 소모임인지. 확인되기 전에는 게시글 본문이 공유되지 않게 false로 둔다
    private var isOpenGroup = false

    private let articleRepository: ArticleRepository

    private let groupRepository = GroupRepository()

    private let preferenceManager = PreferenceManager.shared

    let groupId: String

    let groupKey: String

    var user: User? {
        return preferenceManager.user
    }

    init(groupId: String, groupKey: String) {
        self.groupId = groupId
        self.groupKey = groupKey
        self.articleRepository = ArticleRepository(groupId: groupId, key: groupKey)
        fetchJoinType()
    }

    // 게시글 공유 문구 (Android ShareHelper 대응). 소모임 안에서 쓴 글이 밖으로 나가므로 작성자와 이미지는 넣지 않고,
    // 승인이 필요한 소모임은 본문과 유튜브 링크도 뺀다
    func shareText(for article: ArticleItem) -> String {
        let title = (article.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        var paragraphs = [title.isEmpty ? "[경북대 소모임]" : "[경북대 소모임] \(title)"]

        if isOpenGroup {
            let content = (article.content ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

            if !content.isEmpty {
                paragraphs.append(content.count > Self.maxShareContentLength ? String(content.prefix(Self.maxShareContentLength)) + "…" : content)
            }
            if let videoId = article.youtube?.videoId, !videoId.isEmpty {
                paragraphs.append("https://youtu.be/\(videoId)")
            }
        }
        return paragraphs.joined(separator: "\n\n")
    }

    private func fetchJoinType() {
        groupRepository.getGroup(groupKey: groupKey) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success(let groupItem):
                self?.isOpenGroup = groupItem.joinType == "0"
            case .failure:
                self?.isOpenGroup = false
            }
        }
    }

    func fetchNextPage() {
        guard hasRequestMore else {
            return
        }
        requestId += 1
        let requestId = self.requestId

        articleRepository.getArticleList(cookie: nil, limit: Tab1ViewModel.LIMIT) { [weak self] result in
            guard let self = self, self.requestId == requestId else {
                return
            }
            switch result {
            case .loading:
                self.isLoading = true
            case .success(let articleItemList):
                self.isLoading = false
                self.articleItemList += articleItemList
                self.hasRequestMore = !self.articleRepository.isStopRequestMore
            case .failure(let error):
                self.isLoading = false
                self.message = error.localizedDescription
            }
        }
    }

    func refresh() {
        hasRequestMore = true

        articleRepository.setLastKey(nil)
        articleItemList = []
        fetchNextPage()
        fetchJoinType()
    }
}
