//
//  SeatRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.SeatRemoteDataSource 대응 (경북대 도서관 좌석 JSON)
//

import Foundation

class SeatRemoteDataSource {
    /// 도서관 열람실별 좌석 현황
    /// - Parameter campusId: 1이면 대구, 2면 상주
    func getSeatList(campusId: String, callback: @escaping Callback<[SeatItem]>) {
        callback(.loading)
        HttpClient.request(EndPoint.URL_KNULIBRARY_SEAT.replacingOccurrences(of: "{ID}", with: campusId)) { result in
            switch result {
            case .success(let response):
                guard let data = response.data(using: .utf8),
                      let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                      let dataObject = json["data"] as? [String: Any],
                      let list = dataObject["list"] as? [[String: Any]] else {
                    callback(.failure(AppError(message: "좌석 정보를 불러올수 없습니다.")))
                    return
                }
                callback(.success(list.map { item in
                    SeatItem(
                        id: item["id"] as? Int ?? 0,
                        name: item["name"] as? String ?? "",
                        total: item["total"] as? Int ?? 0,
                        occupied: item["occupied"] as? Int ?? 0,
                        isActive: item["isActive"] as? Bool ?? true
                    )
                }))
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }
}
