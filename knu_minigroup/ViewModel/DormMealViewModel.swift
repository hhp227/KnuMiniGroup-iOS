//
//  DormMealViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.DCDormMealViewModel/BTLDormMealViewModel/SCDormMealViewModel 대응 — 기숙사 식단
//

import Foundation
import Combine

class DormMealViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var mealList = [String]()

    @Published private(set) var message: String?

    let type: DormMealType

    private let mealRepository: MealRepository

    init(type: DormMealType, mealRepository: MealRepository) {
        self.type = type
        self.mealRepository = mealRepository
    }

    func fetchMealList() {
        mealRepository.getDormMealList(type: type) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let mealList):
                self?.isLoading = false
                self?.mealList = mealList
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }
}
