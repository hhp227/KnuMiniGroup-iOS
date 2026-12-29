//
//  UserViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.UserViewModel 대응 — 멤버 정보 창
//

import Foundation
import Combine

class UserViewModel {
    // 학과, 입학년도, 역할, 가입일. 읽기 전에는 nil이다
    @Published private(set) var memberInfo: MemberItem?

    let member: MemberItem

    private let userRepository: UserRepository

    // 내 정보면 메시지 보내기를 숨긴다
    var isAuth: Bool {
        return PreferenceManager.shared.user?.uid == member.uid
    }

    init(member: MemberItem, groupKey: String) {
        self.member = member
        self.userRepository = UserRepository(groupKey: groupKey)
        fetchMemberInfo()
    }

    // 이름과 사진은 목록에서 받은 값으로 먼저 보여주고 나머지는 읽는 대로 채운다
    private func fetchMemberInfo() {
        userRepository.getMemberInfo(uid: member.uid ?? "") { [weak self] result in
            if case .success(let memberInfo) = result {
                self?.memberInfo = memberInfo
            }
        }
    }
}
