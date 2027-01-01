//
//  YoutubeSearchViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.YoutubeSearchViewModel 대응
//

import Foundation
import Combine

class YoutubeSearchViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var youTubeItemList = [YouTubeItem]()

    @Published private(set) var message: String?

    private let youTubeRepository: YouTubeRepository

    // 검색을 이어서 하면 늦게 도착한 이전 결과는 버린다
    private var requestId = 0

    init(youTubeRepository: YouTubeRepository) {
        self.youTubeRepository = youTubeRepository
    }

    func search(query: String) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !query.isEmpty else {
            return
        }
        requestId += 1
        let requestId = self.requestId

        youTubeRepository.searchVideoList(query: query) { [weak self] result in
            guard let self = self, self.requestId == requestId else {
                return
            }
            switch result {
            case .loading:
                self.isLoading = true
            case .success(let youTubeItemList):
                self.isLoading = false
                self.youTubeItemList = youTubeItemList
            case .failure(let error):
                self.isLoading = false
                self.message = error.localizedDescription
            }
        }
    }
}
