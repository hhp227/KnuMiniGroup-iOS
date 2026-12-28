//
//  ScheduleRepository.swift
//  knu_minigroup
//
//  Android의 data.ScheduleRepository 대응
//

import Foundation

class ScheduleRepository {
    private let scheduleRemoteDataSource = ScheduleRemoteDataSource()

    func getDCShuttleSchedule(callback: @escaping Callback<[[String: String]]>) {
        scheduleRemoteDataSource.getDCShuttleSchedule(callback: callback)
    }

    func getSCShuttleSchedule(callback: @escaping Callback<(list: [[String: String]], headers: [String])>) {
        scheduleRemoteDataSource.getSCShuttleSchedule(callback: callback)
    }

    func getAcademicSchedule(year: Int, month: Int, callback: @escaping Callback<[[String: String]]>) {
        scheduleRemoteDataSource.getAcademicSchedule(year: year, month: month, callback: callback)
    }

    func getGroupSchedule(groupKey: String, year: Int, month: Int, callback: @escaping Callback<[[String: String]]>) {
        scheduleRemoteDataSource.getGroupSchedule(groupKey: groupKey, year: year, month: month, callback: callback)
    }

    func addGroupSchedule(groupKey: String, user: User?, content: String, startDate: String, endDate: String, callback: @escaping Callback<String>) {
        scheduleRemoteDataSource.addGroupSchedule(groupKey: groupKey, user: user, content: content, startDate: startDate, endDate: endDate, callback: callback)
    }

    func removeGroupSchedule(groupKey: String, scheduleKey: String, callback: @escaping Callback<Bool>) {
        scheduleRemoteDataSource.removeGroupSchedule(groupKey: groupKey, scheduleKey: scheduleKey, callback: callback)
    }
}
