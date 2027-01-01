//
//  Tab2ViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.Tab2ViewModel 대응 — 그룹 일정과 학사일정 캘린더
//

import Foundation
import Combine

class Tab2ViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var itemList = [[String: String]]()

    // yyyy-MM-dd, 고른 날짜가 없으면 nil
    @Published private(set) var selectedDate: String?

    @Published private(set) var message: String?

    @Published private(set) var calendar = Calendar.current.dateComponents([.year, .month], from: Date())

    private let groupKey: String

    private let isAdmin: Bool

    private var groupScheduleList = [[String: String]]()

    private var academicScheduleList = [[String: String]]()

    private let preferenceManager = PreferenceManager.shared

    private let scheduleRepository: ScheduleRepository

    init(groupKey: String, isAdmin: Bool, scheduleRepository: ScheduleRepository) {
        self.groupKey = groupKey
        self.isAdmin = isAdmin
        self.scheduleRepository = scheduleRepository
    }

    func previousMonth() {
        guard let year = calendar.year, let month = calendar.month else {
            return
        }
        selectedDate = nil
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
        selectedDate = nil
        if month == 12 {
            calendar.year = year + 1
            calendar.month = 1
        } else {
            calendar.month = month + 1
        }
    }

    // 고른 날짜가 포함된 일정을 목록에서 강조한다. 같은 날짜를 다시 누르면 해제된다
    func selectDate(_ date: String) {
        selectedDate = date == selectedDate ? nil : date
    }

    // 새로 등록한 일정이 보이도록 그 일정이 시작하는 달(yyyy-MM-dd)로 옮긴다
    func selectMonth(_ date: String) {
        let values = date.split(separator: "-").compactMap { Int($0) }

        if values.count == 3 {
            selectedDate = nil
            calendar = DateComponents(year: values[0], month: values[1])
        }
    }

    // Android처럼 관찰 중인 calendar 값을 인자로 받아 해당 월의 그룹 일정과 학사일정을 요청
    func fetchDataTask(_ calendar: DateComponents) {
        guard let year = calendar.year, let month = calendar.month else {
            return
        }
        groupScheduleList = []
        academicScheduleList = []
        fetchGroupSchedule(calendar, year: year, month: month)
        fetchAcademicSchedule(calendar, year: year, month: month)
    }

    // 그룹 일정은 등록한 사람과 그룹장만 지울 수 있다
    func canRemove(_ item: [String: String]) -> Bool {
        return item["key"] != nil && (isAdmin || (preferenceManager.user?.uid != nil && preferenceManager.user?.uid == item["uid"]))
    }

    func removeSchedule(_ item: [String: String]) {
        scheduleRepository.removeGroupSchedule(groupKey: groupKey, scheduleKey: item["key"] ?? "") { [weak self] result in
            switch result {
            case .loading:
                break
            case .success:
                self?.groupScheduleList.removeAll { $0["key"] == item["key"] }
                self?.updateItemList()
            case .failure:
                self?.message = "일정을 삭제하지 못했습니다."
            }
        }
    }

    private func fetchGroupSchedule(_ calendar: DateComponents, year: Int, month: Int) {
        scheduleRepository.getGroupSchedule(groupKey: groupKey, year: year, month: month) { [weak self] result in
            // 응답을 기다리는 사이 다른 달로 넘겼다면 버린다
            if let self = self, self.calendar == calendar {
                switch result {
                case .loading:
                    break
                case .success(let scheduleList):
                    self.groupScheduleList = scheduleList
                    self.updateItemList()
                case .failure:
                    self.updateItemList()
                    self.message = "그룹 일정을 불러오지 못했습니다."
                }
            }
        }
    }

    private func fetchAcademicSchedule(_ calendar: DateComponents, year: Int, month: Int) {
        scheduleRepository.getAcademicSchedule(year: year, month: month) { [weak self] result in
            if let self = self, self.calendar == calendar {
                switch result {
                case .loading:
                    self.isLoading = true
                case .success(let scheduleList):
                    self.isLoading = false
                    self.academicScheduleList = scheduleList
                    self.updateItemList()
                case .failure(let error):
                    self.isLoading = false
                    self.updateItemList()
                    self.message = error.localizedDescription
                }
            }
        }
    }

    // 달력(0번 자리), 그룹 일정, 학사일정 순으로 보여준다
    private func updateItemList() {
        itemList = [[:]] + groupScheduleList + academicScheduleList
    }
}
