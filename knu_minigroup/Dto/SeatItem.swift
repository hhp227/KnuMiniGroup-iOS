//
//  SeatItem.swift
//  knu_minigroup
//
//  Android의 dto.SeatItem 대응
//

import Foundation

struct SeatItem {
    let id: Int

    let name: String

    let total: Int

    let occupied: Int

    // 지금 이용할 수 있는 열람실인지
    let isActive: Bool
}
