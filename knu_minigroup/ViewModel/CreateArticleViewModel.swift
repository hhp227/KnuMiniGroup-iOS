//
//  CreateArticleViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.CreateArticleViewModel 대응 — 게시글 작성/수정
//

import Foundation
import Combine
import UIKit

class CreateArticleViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var isDone = false

    @Published private(set) var message: String?

    let groupId: String

    let groupKey: String

    // 수정 모드일 경우에만 값이 있음
    var articleKey: String?

    // 첨부한 유튜브 영상. 보낼 때 contents에서 꺼낸다
    private var youTubeItem: YouTubeItem?

    // 첨부한 투표. 보낼 때 contents에서 꺼낸다
    private var pollItem: PollItem?

    private let articleRepository: ArticleRepository

    private let preferenceManager = PreferenceManager.shared

    var user: User? {
        return preferenceManager.user
    }

    init(groupId: String, groupKey: String, articleKey: String? = nil, articleRepository: ArticleRepository) {
        self.groupId = groupId
        self.groupKey = groupKey
        self.articleKey = articleKey
        self.articleRepository = articleRepository
    }

    /// - Parameter contents: 작성 화면의 항목들. 새로 첨부한 이미지는 순서대로 업로드하고, 이미 올라가 있는 이미지는 그대로 두어 URL 목록으로 넘긴다.
    func actionSend(title: String, content: String, contents: [WriteItem] = []) {
        guard user != nil else {
            return
        }
        guard !title.isEmpty else {
            message = "제목을 입력하세요."
            return
        }
        let hasVideoOrPoll = contents.contains {
            switch $0 {
            case .VideoItem, .PollAttachment:
                return true
            default:
                return false
            }
        }

        guard !content.isEmpty || hasVideoOrPoll else {
            message = "내용을 입력하세요."
            return
        }
        isLoading = true
        youTubeItem = nil
        pollItem = nil
        uploadImages(contents, uploaded: []) { [weak self] imageList in
            self?.submit(title: title, content: content, imageList: imageList)
        }
    }

    /// Android의 uploadProcess처럼 한 장씩 순서대로 올린다. 순서를 지켜야 본문의 이미지 순서가 유지된다.
    private func uploadImages(_ items: [WriteItem], uploaded: [String], completion: @escaping ([String]) -> Void) {
        if let item = items.first {
            let remaining = Array(items.dropFirst())

            if case let .RemoteImageItem(imageUrl) = item {
                uploadImages(remaining, uploaded: uploaded + [imageUrl], completion: completion)
            } else if case var .VideoItem(youTubeItem) = item {
                youTubeItem.position = uploaded.count // 앞에서부터 처리하므로 지금까지 담긴 이미지 수가 곧 영상의 위치다
                self.youTubeItem = youTubeItem
                uploadImages(remaining, uploaded: uploaded, completion: completion)
            } else if case let .PollAttachment(pollItem) = item {
                self.pollItem = pollItem
                uploadImages(remaining, uploaded: uploaded, completion: completion)
            } else if case let .ImageItem(image) = item, let imageData = image.jpegData(compressionQuality: 0.8) {
                articleRepository.addArticleImage(cookie: preferenceManager.user?.uid, imageData: imageData) { [weak self] result in
                    switch result {
                    case .loading:
                        break
                    case .success(let imageUrl):
                        self?.uploadImages(remaining, uploaded: uploaded + [imageUrl], completion: completion)
                    case .failure(let error):
                        self?.isLoading = false
                        self?.message = error.localizedDescription
                    }
                }
            } else {
                uploadImages(remaining, uploaded: uploaded, completion: completion)
            }
        } else {
            completion(uploaded)
        }
    }

    private func submit(title: String, content: String, imageList: [String]) {
        guard let user = user else {
            return
        }
        if let articleKey = articleKey {
            articleRepository.setArticle(articleKey: articleKey, title: title, content: content, imageList: imageList, youTubeItem: youTubeItem, pollItem: pollItem) { [weak self] result in
                switch result {
                case .loading:
                    break
                case .success:
                    self?.isLoading = false
                    self?.isDone = true
                case .failure(let error):
                    self?.isLoading = false
                    self?.message = error.localizedDescription
                }
            }
        } else {
            articleRepository.addArticle(user: user, title: title, content: content, imageList: imageList, youTubeItem: youTubeItem, pollItem: pollItem) { [weak self] result in
                switch result {
                case .loading:
                    break
                case .success:
                    self?.isLoading = false
                    self?.isDone = true
                case .failure(let error):
                    self?.isLoading = false
                    self?.message = error.localizedDescription
                }
            }
        }
    }
}
