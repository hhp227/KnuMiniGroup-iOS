//
//  CreateScheduleViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.CreateScheduleViewModel 대응 — 그룹 일정 등록
//

import Foundation
import Combine

class CreateScheduleViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var message: String?

    // 등록에 성공하면 시작일(yyyy-MM-dd)이 들어온다
    @Published private(set) var result: String?

    private let groupKey: String

    private let preferenceManager = PreferenceManager.shared

    private let scheduleRepository: ScheduleRepository

    init(groupKey: String, scheduleRepository: ScheduleRepository) {
        self.groupKey = groupKey
        self.scheduleRepository = scheduleRepository
    }

    func actionSend(content: String, startDate: Date, endDate: Date) {
        let text = content.trimmingCharacters(in: .whitespacesAndNewlines)
        let start = DateUtil.getDate(startDate)
        let end = DateUtil.getDate(endDate)

        if text.isEmpty {
            message = "일정 내용을 입력하세요."
        } else if end < start {
            message = "종료일이 시작일보다 빠릅니다."
        } else if !isLoading {
            scheduleRepository.addGroupSchedule(groupKey: groupKey, user: preferenceManager.user, content: text, startDate: start, endDate: end) { [weak self] result in
                switch result {
                case .loading:
                    self?.isLoading = true
                case .success(let startDate):
                    self?.isLoading = false
                    self?.result = startDate
                case .failure:
                    self?.isLoading = false
                    self?.message = "일정을 등록하지 못했습니다."
                }
            }
        }
    }
}
