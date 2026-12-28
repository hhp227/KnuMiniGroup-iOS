//
//  DateUtil.swift
//  knu_minigroup
//
//  Android의 helper.DateUtil 대응
//

import Foundation

enum DateUtil {
    // 타임스탬프(ms)를 "n분전/n시간전/날짜" 형태로 반환
    static func getPeriodTime(_ timestamp: Int64) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
        let diff = Date().timeIntervalSince(date)

        switch diff {
        case ..<60:
            return "방금전"
        case ..<3600:
            return "\(Int(diff / 60))분전"
        case ..<86400:
            return "\(Int(diff / 3600))시간전"
        default:
            let formatter = DateFormatter()

            formatter.dateFormat = "yyyy.MM.dd"
            return formatter.string(from: date)
        }
    }
}
