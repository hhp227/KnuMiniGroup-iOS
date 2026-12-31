//
//  YouTubeRepository.swift
//  knu_minigroup
//
//  글에 첨부할 유튜브 영상 검색
//

import Foundation

class YouTubeRepository {
    private let youTubeRemoteDataSource = YouTubeRemoteDataSource()

    func searchVideoList(query: String, callback: @escaping Callback<[YouTubeItem]>) {
        youTubeRemoteDataSource.searchVideoList(query: query, callback: callback)
    }
}
