//
//  MainViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.GroupMainViewModel 대응 — 가입된 소모임 + 인기 소모임
//

import Foundation
import Combine

class MainViewModel {
    private static let recentArticleLimit = 3

    @Published private(set) var isLoading = false

    @Published private(set) var groupItemList = [(key: String, value: GroupItem)]()

    @Published private(set) var popularItemList = [GroupItem]()

    // 아직 불러오지 못했으면 nil이고, 화면은 그동안 섹션을 숨긴다
    @Published private(set) var recentArticleItemList: [RecentArticleItem]?

    @Published private(set) var recommendedItemList = [(key: String, value: GroupItem)]()

    @Published private(set) var message: String?

    // 최초 로딩(성공) 완료 여부 — 완료 전에는 빈 목록을 "그룹 없음"으로 판단하지 않는다
    private(set) var isLoaded = false

    private let groupRepository = GroupRepository()

    private let articleRepository = ArticleRepository()

    // 새로고침이 겹치면 늦게 도착한 이전 응답은 버린다
    private var feedRequestId = 0

    private let preferenceManager = PreferenceManager.shared

    private let authRepository = AuthRepository()

    var user: User? {
        return preferenceManager.user
    }

    // 배너는 로딩이 끝나 가입중인 그룹이 없다고 확정된 경우에만 노출 (Android GroupGridAdapter 대응)
    var showsEmptyBanner: Bool {
        return isLoaded && groupItemList.isEmpty
    }

    init() {
        // 앱 재실행 시 서버 응답을 기다리지 않고 마지막 목록을 즉시 표시
        groupItemList = groupRepository.getCachedJoinedGroupList(uid: user?.uid)
    }

    func fetchGroupList() {
        guard let user = user else {
            return
        }
        groupRepository.getJoinedGroupList(user: user) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let groupItemList):
                self?.isLoading = false
                self?.isLoaded = true
                self?.groupItemList = groupItemList
                // 가입중인 그룹이 없을 때만 빈 화면에 인기 모임을 채운다 (Android GroupMainViewModel 대응)
                if groupItemList.isEmpty {
                    self?.fetchPopularGroupList()
                } else {
                    self?.fetchFeed(user: user, groupItemList: groupItemList)
                }
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    // 새로운 소식 + 추천 모임. 추천은 부가 정보라 실패해도 알리지 않는다
    private func fetchFeed(user: User, groupItemList: [(key: String, value: GroupItem)]) {
        feedRequestId += 1
        let requestId = feedRequestId

        articleRepository.getRecentArticleList(groupItemList: groupItemList, limit: Self.recentArticleLimit) { [weak self] result in
            guard let self = self, self.feedRequestId == requestId else {
                return
            }
            switch result {
            case .loading:
                break
            case .success(let recentArticleItemList):
                self.recentArticleItemList = recentArticleItemList
            case .failure(let error):
                self.message = error.localizedDescription
            }
        }
        groupRepository.getRecommendedGroupList(user: user, joinedCount: groupItemList.count) { [weak self] result in
            guard let self = self, self.feedRequestId == requestId, case .success(let recommendedItemList) = result else {
                return
            }
            self.recommendedItemList = recommendedItemList
        }
    }

    func fetchPopularGroupList() {
        groupRepository.getPopularGroupList(cookie: nil) { [weak self] result in
            switch result {
            case .loading:
                break
            case .success(let popularItemList):
                self?.popularItemList = popularItemList
            case .failure:
                self?.popularItemList = []
            }
        }
    }

    func logout() {
        authRepository.logout()
    }
}
