//
//  ScheduleRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.ScheduleRemoteDataSource 대응 (경북대 셔틀버스·학사일정 페이지 HTML 파싱, 그룹 일정은 Firebase)
//

import Foundation
import FirebaseDatabase

class ScheduleRemoteDataSource {
    // 대구캠퍼스 셔틀
    func getDCShuttleSchedule(callback: @escaping Callback<[[String: String]]>) {
        callback(.loading)
        HttpClient.request(EndPoint.URL_SHUTTLE.replacingOccurrences(of: "{SHUTTLE}", with: "map03")) { result in
            switch result {
            case .success(let response):
                var shuttleList = [[String: String]]()
                let tables = HtmlUtil.tables(in: response)

                for a in 0..<min(3, tables.count) {
                    let trs = HtmlUtil.rows(in: tables[a])

                    for i in 0..<trs.count {
                        let j = i - 1
                        let ths = HtmlUtil.cells(in: trs[i], tag: "th")
                        let tds = HtmlUtil.cells(in: trs[i], tag: "td")

                        guard let col1 = ths.first else {
                            continue
                        }
                        var map1 = [String: String]()
                        var map2 = [String: String]()

                        map1["col1"] = col1
                        if i != 0 {
                            guard let col2 = tds.first else {
                                continue
                            }
                            map1["col2"] = col2
                            shuttleList.insert(map1, at: a == 0 ? min(j, shuttleList.count) : shuttleList.count)
                            if ths.count > 1 && tds.count > 1 {
                                map2["col1"] = ths[1]
                                map2["col2"] = tds[1]
                                if !ths[1].isEmpty || !tds[1].isEmpty {
                                    shuttleList.append(map2)
                                }
                            }
                        } else {
                            shuttleList.insert(map1, at: a == 0 ? min(i, shuttleList.count) : shuttleList.count)
                        }
                    }
                }
                callback(.success(shuttleList))
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }

    // 상주캠퍼스 셔틀 — (시간표 목록, 헤더 목록) 반환
    func getSCShuttleSchedule(callback: @escaping Callback<(list: [[String: String]], headers: [String])>) {
        callback(.loading)
        HttpClient.request(EndPoint.URL_SHUTTLE.replacingOccurrences(of: "{SHUTTLE}", with: "map03_02")) { result in
            switch result {
            case .success(let response):
                guard let table = HtmlUtil.tables(in: response).first else {
                    callback(.failure(AppError(message: "시간표를 불러올수 없습니다.")))
                    return
                }
                let trs = HtmlUtil.rows(in: table)
                let headers = trs.first.map { HtmlUtil.cells(in: $0, tag: "th") } ?? []
                var shuttleList = [[String: String]]()

                for i in 1..<trs.count {
                    let tds = HtmlUtil.cells(in: trs[i], tag: "td")

                    guard tds.count >= 6 else {
                        continue
                    }
                    var map = [String: String]()

                    map["col1"] = String(i)
                    for c in 0..<6 {
                        map["col\(c + 2)"] = tds[c]
                    }
                    shuttleList.append(map)
                }
                callback(.success((shuttleList, headers)))
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }

    // 선택한 달에 걸쳐 있는 학사일정을 가져온다
    func getAcademicSchedule(year: Int, month: Int, callback: @escaping Callback<[[String: String]]>) {
        callback(.loading)
        HttpClient.request(EndPoint.URL_SCHEDULE.replacingOccurrences(of: "{YEAR}", with: String(year))) { result in
            switch result {
            case .success(let response):
                if let range = response.range(of: "<div id=\"calendar\"") {
                    callback(.success(ScheduleRemoteDataSource.parseSchedule(String(response[range.lowerBound...]), year: year, month: month)))
                } else {
                    callback(.failure(AppError(message: "학사일정을 불러오지 못했습니다.")))
                }
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }

    // 1년치 일정이 <li><span class="day">01.04(월)</span>시무식 (1.4.)</li> 형태로 내려온다. 이 중 선택한 달에 걸쳐 있는 일정만 고른다
    private static func parseSchedule(_ html: String, year: Int, month: Int) -> [[String: String]] {
        return matches(of: "<li>\\s*<span class=\"day\">\\s*(\\d{2}\\.\\d{2})[^<]*</span>(.*?)</li>", in: html).compactMap { groups in
            let start = groups[0]
            let content = HtmlUtil.text(groups[1])
            let end = endDate(start: start, content: content)

            // 해를 넘기는 일정(12.28 ~ 01.04)은 끝나는 달이 더 작다
            if let startMonth = Int(start.prefix(2)), let endMonth = Int(end.prefix(2)), startMonth == month || (startMonth < month && month <= endMonth) {
                return [
                    "날짜": start == end ? start : "\(start) ~ \(end)",
                    "내용": content,
                    "startDate": "\(year)-" + start.replacingOccurrences(of: ".", with: "-"),
                    "endDate": "\(endMonth < startMonth ? year + 1 : year)-" + end.replacingOccurrences(of: ".", with: "-")
                ]
            } else {
                return nil
            }
        }
    }

    // 끝나는 날은 따로 내려오지 않으므로 기간(~)이 적힌 문구의 마지막 날짜를 쓴다
    private static func endDate(start: String, content: String) -> String {
        if content.contains("~"), let groups = matches(of: "(\\d{1,2})\\.\\s*(\\d{1,2})", in: content).last, let month = Int(groups[0]), let day = Int(groups[1]) {
            return String(format: "%02d.%02d", month, day)
        } else {
            return start
        }
    }

    // 정규식에 맞는 곳마다 괄호로 묶은 두 부분을 돌려준다
    private static func matches(of pattern: String, in text: String) -> [[String]] {
        let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators])

        return regex?.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (1...2).map { index in Range(match.range(at: index), in: text).map { String(text[$0]) } ?? "" }
        } ?? []
    }

    // 선택한 달에 걸쳐 있는 그룹 일정을 시작일 순으로 가져온다
    func getGroupSchedule(groupKey: String, year: Int, month: Int, callback: @escaping Callback<[[String: String]]>) {
        let yearMonth = String(format: "%d-%02d", year, month)

        if !groupKey.isEmpty {
            callback(.loading)
            Database.database().reference(withPath: "Schedules").child(groupKey).observeSingleEvent(of: .value, with: { dataSnapshot in
                var scheduleList = [(startDate: String, item: [String: String])]()

                for case let snapshot as DataSnapshot in dataSnapshot.children {
                    let value = snapshot.value as? [String: Any]

                    // yyyy-MM-dd 문자열 비교
                    if let startDate = value?["startDate"] as? String, let endDate = value?["endDate"] as? String,
                       startDate.count == 10, endDate.count == 10, startDate.prefix(7) <= yearMonth, endDate.prefix(7) >= yearMonth {
                        scheduleList.append((startDate, [
                            "key": snapshot.key,
                            "uid": value?["uid"] as? String ?? "",
                            "name": value?["name"] as? String ?? "",
                            "startDate": startDate,
                            "endDate": endDate,
                            "날짜": ScheduleRemoteDataSource.period(startDate, endDate),
                            "내용": value?["content"] as? String ?? ""
                        ]))
                    }
                }
                callback(.success(scheduleList.sorted { $0.startDate < $1.startDate }.map { $0.item }))
            }, withCancel: { error in
                callback(.failure(error))
            })
        } else {
            callback(.success([]))
        }
    }

    func addGroupSchedule(groupKey: String, user: User?, content: String, startDate: String, endDate: String, callback: @escaping Callback<String>) {
        if !groupKey.isEmpty, let user = user, let uid = user.uid {
            let map: [String: Any] = [
                "uid": uid,
                "name": user.name ?? "",
                "content": content,
                "startDate": startDate,
                "endDate": endDate,
                "timestamp": Int64(Date().timeIntervalSince1970 * 1000)
            ]

            callback(.loading)
            Database.database().reference(withPath: "Schedules").child(groupKey).childByAutoId().setValue(map) { error, _ in
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(startDate))
                }
            }
        } else {
            callback(.failure(AppError(message: "그룹 정보가 없습니다.")))
        }
    }

    func removeGroupSchedule(groupKey: String, scheduleKey: String, callback: @escaping Callback<Bool>) {
        // 빈 경로로 지우면 그룹의 일정이 통째로 지워진다
        if !groupKey.isEmpty && !scheduleKey.isEmpty {
            callback(.loading)
            Database.database().reference(withPath: "Schedules").child(groupKey).child(scheduleKey).removeValue { error, _ in
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(true))
                }
            }
        } else {
            callback(.failure(AppError(message: "일정 정보가 없습니다.")))
        }
    }

    // 2026-03-03 → 03.03, 기간이면 03.30 ~ 04.08
    private static func period(_ startDate: String, _ endDate: String) -> String {
        let start = startDate.suffix(5).replacingOccurrences(of: "-", with: ".")
        let end = endDate.suffix(5).replacingOccurrences(of: "-", with: ".")

        return startDate == endDate ? start : "\(start) ~ \(end)"
    }
}
