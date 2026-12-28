//
//  Tab2ViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.Tab2ViewModel 대응 — 학사일정 캘린더
//

import Foundation
import Combine

class Tab2ViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var itemList = [[String: String]]()

    @Published private(set) var message: String?

    @Published private(set) var calendar = Calendar.current.dateComponents([.year, .month], from: Date())

    private let scheduleRepository = ScheduleRepository()

    func previousMonth() {
        guard let year = calendar.year, let month = calendar.month else {
            return
        }
        if month == 1 {
            calendar.year = year - 1
            calendar.month = 12
        } else {
            calendar.month = month - 1
        }
    }

    func nextMonth() {
        guard let year = calendar.year, let month = calendar.month else {
            return
        }
        if month == 12 {
            calendar.year = year + 1
            calendar.month = 1
        } else {
            calendar.month = month + 1
        }
    }

    // Android처럼 관찰 중인 calendar 값을 인자로 받아 해당 월의 학사일정을 요청
    func fetchDataTask(_ calendar: DateComponents) {
        guard let year = calendar.year, let month = calendar.month else {
            return
        }
        scheduleRepository.getAcademicSchedule(year: year, month: month) { [weak self] result in
            // 응답을 기다리는 사이 다른 달로 넘겼다면 버린다
            if let self = self, self.calendar == calendar {
                switch result {
                case .loading:
                    self.isLoading = true
                case .success(let scheduleList):
                    self.isLoading = false
                    self.itemList = [[:]] + scheduleList // 0번은 달력 자리
                case .failure(let error):
                    self.isLoading = false
                    self.itemList = [[:]]
                    self.message = error.localizedDescription
                }
            }
        }
    }
}
