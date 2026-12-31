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

    // 타임스탬프(ms)를 날짜와 시각으로 반환 (Android DateUtil.getDateString 대응, 예: 2026.12.29 오후 3:24:01)
    static func getDateString(_ timestamp: Int64) -> String {
        let formatter = DateFormatter()

        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "yyyy.MM.dd a h:mm:ss"
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000))
    }

    // 서버에 저장하는 날짜 형식(yyyy-MM-dd). 기기의 달력 설정(불기 등)에 영향받지 않게 로케일을 고정한다
    static func getDate(_ date: Date) -> String {
        let formatter = DateFormatter()

        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    // date가 시작일과 종료일 사이에 있는지 본다 (모두 yyyy-MM-dd). 날짜가 없으면 false다
    static func isBetween(_ date: String, startDate: String?, endDate: String?) -> Bool {
        if let startDate = startDate, let endDate = endDate {
            return startDate <= date && date <= endDate
        } else {
            return false
        }
    }
}
