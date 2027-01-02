//
//  ArticleViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.ArticleViewModel 대응 — 게시글 상세 + 댓글
//

import Foundation
import Combine

class ArticleViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var articleItem: ArticleItem?

    @Published private(set) var replyItemList = [(key: String, value: ReplyItem)]()

    @Published private(set) var poll: PollItem?

    // 투표하거나 취소할 때마다 값을 보낸다
    let voteSucceeded = PassthroughSubject<Void, Never>()

    // 투표에 실패할 때마다 값을 보낸다
    let voteFailed = PassthroughSubject<Void, Never>()

    // 항목 이름과 그 항목에 투표한 사람들의 이름
    let voters = PassthroughSubject<(option: String, names: [String]), Never>()

    @Published private(set) var isArticleRemoved = false

    @Published private(set) var message: String?

    let groupId: String

    let groupKey: String

    let articleKey: String

    private let articleRepository: ArticleRepository

    private let replyRepository: ReplyRepository

    private let userRepository: UserRepository

    private let preferenceManager = PreferenceManager.shared

    var user: User? {
        return preferenceManager.user
    }

    init(groupId: String,
         groupKey: String,
         articleKey: String,
         articleRepository: ArticleRepository,
         replyRepository: ReplyRepository,
         userRepository: UserRepository) {
        self.groupId = groupId
        self.groupKey = groupKey
        self.articleKey = articleKey
        self.articleRepository = articleRepository
        self.replyRepository = replyRepository
        self.userRepository = userRepository
        observePoll()
    }

    deinit {
        articleRepository.removePollObserver()
    }

    private func observePoll() {
        articleRepository.observePoll(articleKey: articleKey) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success(let poll):
                self?.poll = poll
            case .failure(let error):
                self?.message = error.localizedDescription
            }
        }
    }

    /// - Parameter optionIndex: 고른 항목의 순번. nil이면 투표를 취소한다
    func vote(optionIndex: Int?) {
        guard let poll = poll, let uid = user?.uid else {
            voteFailed.send()
            return
        }
        articleRepository.vote(articleKey: articleKey, uid: uid, pollCreatedAt: poll.createdAt, optionIndex: optionIndex) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success(let optionIndex):
                self?.voteSucceeded.send()
                self?.message = optionIndex != nil ? "투표했습니다." : "투표를 취소했습니다."
            case .failure(let error):
                self?.voteFailed.send()
                self?.message = error.localizedDescription
            }
        }
    }

    func fetchVoters(optionIndex: Int) {
        guard let poll = poll, !poll.anonymous, poll.options.indices.contains(optionIndex) else {
            return
        }
        let group = DispatchGroup()
        var names = [String]()

        for uid in poll.voters(at: optionIndex) {
            group.enter()
            userRepository.getUserName(uid: uid) { result in
                switch result {
                case .loading:
                    break
                case .success(let name):
                    names.append(name.flatMap { $0.isEmpty ? nil : $0 } ?? "알 수 없음")
                    group.leave()
                case .failure:
                    names.append("알 수 없음")
                    group.leave()
                }
            }
        }
        group.notify(queue: .main) { [weak self] in
            self?.voters.send((option: poll.options[optionIndex], names: names.sorted()))
        }
    }

    func fetchArticleData() {
        articleRepository.getArticleData(articleKey: articleKey) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let articleItem):
                self?.isLoading = false
                self?.articleItem = articleItem
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    func fetchReplyList() {
        replyRepository.getReplyList { [weak self] result in
            switch result {
            case .loading:
                break
            case .success(let replyItemList):
                self?.replyItemList = replyItemList
            case .failure(let error):
                self?.message = error.localizedDescription
            }
        }
    }

    func addReply(text: String) {
        guard let user = user else {
            return
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            message = "내용을 입력하세요."
            return
        }
        replyRepository.addReply(user: user, text: trimmed) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success:
                self?.fetchReplyList()
            case .failure(let error):
                self?.message = error.localizedDescription
            }
        }
    }

    func removeArticle() {
        articleRepository.removeArticle(articleKey: articleKey) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success:
                self?.isLoading = false
                self?.isArticleRemoved = true
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    func removeReply(replyKey: String) {
        replyRepository.removeReply(replyKey: replyKey) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success:
                self?.fetchReplyList()
            case .failure(let error):
                self?.message = error.localizedDescription
            }
        }
    }

    func refresh() {
        fetchArticleData()
        fetchReplyList()
    }
}
