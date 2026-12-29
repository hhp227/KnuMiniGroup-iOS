//
//  SeatRepository.swift
//  knu_minigroup
//
//  Android의 data.SeatRepository 대응
//

import Foundation

class SeatRepository {
    private let seatRemoteDataSource = SeatRemoteDataSource()

    func getSeatList(campusId: String, callback: @escaping Callback<[SeatItem]>) {
        seatRemoteDataSource.getSeatList(campusId: campusId, callback: callback)
    }
}
