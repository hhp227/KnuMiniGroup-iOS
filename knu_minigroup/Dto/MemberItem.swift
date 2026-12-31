//
//  MemberItem.swift
//  knu_minigroup
//
//  Android의 dto.MemberItem 대응
//

import Foundation

struct MemberItem {
    var uid: String?

    var name: String?

    var value: String?

    var stuNum: String?

    var dept: String?

    var div: String?

    var regDate: String?

    // 가입 승인을 기다리는 중인지
    var isPending: Bool

    init(uid: String?, name: String?, value: String? = nil, stuNum: String? = nil, dept: String? = nil, div: String? = nil, regDate: String? = nil, isPending: Bool = false) {
        self.uid = uid
        self.name = name
        self.value = value
        self.stuNum = stuNum
        self.dept = dept
        self.div = div
        self.regDate = regDate
        self.isPending = isPending
    }

    // 학과와 입학년도 중 있는 것만 잇는다 (예: 컴퓨터학부 · 21학번)
    var schoolInfo: String {
        return [dept, stuNum].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
