//
//  AppUpdateRepository.swift
//  knu_minigroup
//
//  Android의 data.AppUpdateRepository 대응
//

import Foundation

class AppUpdateRepository {
    private static let postponeInterval: TimeInterval = 24 * 60 * 60

    private let appUpdateRemoteDataSource = AppUpdateRemoteDataSource()

    private let appUpdateLocalDataSource = AppUpdateLocalDataSource()

    /// 알려야 할 새 버전을 넘긴다. 새 버전이 없거나 미룬 지 하루가 지나지 않았으면 nil이다.
    func getAvailableUpdate(callback: @escaping Callback<AppUpdate?>) {
        appUpdateRemoteDataSource.getAvailableUpdate { [weak self] result in
            if case .success(let update?) = result, self?.isPostponed(update) == true {
                callback(.success(nil))
            } else {
                callback(result)
            }
        }
    }

    func postpone(_ update: AppUpdate) {
        appUpdateLocalDataSource.setPostponed(version: update.version, date: Date())
    }

    private func isPostponed(_ update: AppUpdate) -> Bool {
        guard appUpdateLocalDataSource.postponedVersion == update.version, let postponedDate = appUpdateLocalDataSource.postponedDate else {
            return false
        }
        let elapsed = Date().timeIntervalSince(postponedDate)

        // 기기 시계를 되돌리면 경과 시간이 음수가 되므로 그때는 다시 알린다
        return elapsed >= 0 && elapsed < Self.postponeInterval
    }
}
