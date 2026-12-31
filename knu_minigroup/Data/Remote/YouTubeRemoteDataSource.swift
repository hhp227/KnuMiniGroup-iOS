//
//  YouTubeRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 viewmodel.YoutubeSearchViewModel이 하던 유튜브 검색 요청 대응
//

import Foundation

class YouTubeRemoteDataSource {
    private static let maxResults = 50

    private static let failureMessage = "검색 결과를 불러오지 못했습니다."

    func searchVideoList(query: String, callback: @escaping Callback<[YouTubeItem]>) {
        var components = URLComponents(string: EndPoint.URL_YOUTUBE_API)

        components?.queryItems = [
            URLQueryItem(name: "part", value: "snippet"),
            URLQueryItem(name: "key", value: EndPoint.YOUTUBE_API_KEY),
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: String(YouTubeRemoteDataSource.maxResults)),
            URLQueryItem(name: "type", value: "video") // 채널과 재생목록은 첨부할 수 없다
        ]
        // URLComponents는 +를 그대로 두는데 서버는 이를 공백으로 읽는다
        let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")

        components?.percentEncodedQuery = encodedQuery
        callback(.loading)
        HttpClient.request(components?.string ?? "") { result in
            switch result {
            case .success(let response):
                let json = (try? JSONSerialization.jsonObject(with: Data(response.utf8))) as? [String: Any]

                if let items = json?["items"] as? [[String: Any]] {
                    callback(.success(items.compactMap(YouTubeRemoteDataSource.parseItem)))
                } else {
                    // 사용량 초과 같은 오류는 {"error": {"message": ...}}로 온다
                    let message = (json?["error"] as? [String: Any])?["message"] as? String

                    callback(.failure(AppError(message: message ?? YouTubeRemoteDataSource.failureMessage)))
                }
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }

    private static func parseItem(_ item: [String: Any]) -> YouTubeItem? {
        guard let videoId = (item["id"] as? [String: Any])?["videoId"] as? String, let snippet = item["snippet"] as? [String: Any] else {
            return nil
        }
        let thumbnails = snippet["thumbnails"] as? [String: Any]

        // 제목은 &quot; 같은 HTML 엔티티가 섞여 온다
        return YouTubeItem(
            videoId: videoId,
            publishedAt: snippet["publishedAt"] as? String,
            title: (snippet["title"] as? String).map(HtmlUtil.text(_:)),
            thumbnail: (thumbnails?["medium"] as? [String: Any])?["url"] as? String,
            channelTitle: snippet["channelTitle"] as? String
        )
    }
}
