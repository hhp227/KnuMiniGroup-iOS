//
//  MemberManagementViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.MemberManagementViewModel 대응 — 회원 목록과 가입 승인/거절
//

import Foundation
import Combine

class MemberManagementViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var memberItemList = [MemberItem]()

    @Published private(set) var message: String?

    private let userRepository: UserRepository

    init(groupKey: String) {
        userRepository = UserRepository(groupKey: groupKey)
    }

    func fetchMemberList() {
        userRepository.getManagedMemberList { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let memberItemList):
                self?.isLoading = false
                self?.memberItemList = memberItemList
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    func approveMember(_ memberItem: MemberItem) {
        guard let uid = memberItem.uid, !isLoading else {
            return
        }
        userRepository.approveMember(uid: uid) { [weak self] result in
            self?.handle(result, successMessage: "\(memberItem.name ?? uid)님의 가입을 승인했습니다.")
        }
    }

    func rejectMember(_ memberItem: MemberItem) {
        guard let uid = memberItem.uid, !isLoading else {
            return
        }
        userRepository.rejectMember(uid: uid) { [weak self] result in
            self?.handle(result, successMessage: "\(memberItem.name ?? uid)님의 가입 신청을 거절했습니다.")
        }
    }

    // 실패는 대부분 그 사이 신청이 취소된 경우라, 실패해도 목록을 다시 읽어 화면을 맞춘다
    private func handle(_ result: Resource<Bool>, successMessage: String) {
        switch result {
        case .loading:
            isLoading = true
        case .success:
            isLoading = false
            message = successMessage
            fetchMemberList()
        case .failure(let error):
            isLoading = false
            message = error.localizedDescription
            fetchMemberList()
        }
    }
}
