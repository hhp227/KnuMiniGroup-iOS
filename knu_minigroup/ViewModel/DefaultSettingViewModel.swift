//
//  DefaultSettingViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.DefaultSettingViewModel 대응 — 모임정보 조회/수정
//

import UIKit
import Combine

class DefaultSettingViewModel {
    @Published private(set) var isLoading = false

    // 처음 읽어온 모임정보
    @Published private(set) var groupItem: GroupItem?

    // 수정이 끝난 모임정보
    @Published private(set) var updatedGroupItem: GroupItem?

    @Published private(set) var message: String?

    // 새로 고른 커버. nil이면 기존 커버를 유지한다
    var image: UIImage?

    private let groupKey: String

    private let groupRepository: GroupRepository

    init(groupKey: String, groupRepository: GroupRepository) {
        self.groupKey = groupKey
        self.groupRepository = groupRepository
    }

    func fetchGroup() {
        groupRepository.getGroup(groupKey: groupKey) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let groupItem):
                self?.isLoading = false
                self?.groupItem = groupItem
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    func updateGroup(title: String, description: String, isAutoJoin: Bool) {
        // 모임정보를 읽기 전에 저장하면 가입방식이 기본값으로 바뀐다
        guard !isLoading, let groupItem = groupItem else {
            return
        }
        guard !title.isEmpty else {
            message = "그룹이름을 입력하세요."
            return
        }
        guard !description.isEmpty else {
            message = "그룹설명을 입력하세요."
            return
        }
        groupRepository.setGroup(cookie: nil, groupKey: groupKey, groupId: groupItem.id ?? groupKey, groupName: title, description: description, joinType: isAutoJoin ? "0" : "1", imageData: image?.jpegData(compressionQuality: 0.8)) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let groupItem):
                self?.isLoading = false
                self?.message = "소모임 변경 완료"
                self?.updatedGroupItem = groupItem
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }
}
