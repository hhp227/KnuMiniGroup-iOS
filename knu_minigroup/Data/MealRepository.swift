//
//  MealRepository.swift
//  knu_minigroup
//
//  Android의 data.MealRepository 대응
//

import Foundation

enum DormMealType: CaseIterable {
    case dc

    case btl

    case sc

    // Android MealViewModel의 탭 이름과 동일
    var title: String {
        switch self {
        case .dc:
            return "문화관"
        case .btl:
            return "BTL"
        case .sc:
            return "상주생활관"
        }
    }
}

class MealRepository {
    static let KEY_BREAKFAST = "breakfast"
    static let KEY_LAUNCH = "lunch"
    static let KEY_DINNER = "dinner"

    private let mealRemoteDataSource = MealRemoteDataSource()

    func getStudentMealList(id: Int, callback: @escaping Callback<[(key: String, value: String)]>) {
        mealRemoteDataSource.getStudentMealList(id: id, callback: callback)
    }

    func getDormMealList(type: DormMealType, callback: @escaping Callback<[String]>) {
        switch type {
        case .dc:
            mealRemoteDataSource.getDormMealList(id: "2", callback: callback)
        case .btl:
            mealRemoteDataSource.getDormMealList(id: "3", callback: callback)
        case .sc:
            mealRemoteDataSource.getSCDormMealList(callback: callback)
        }
    }
}
