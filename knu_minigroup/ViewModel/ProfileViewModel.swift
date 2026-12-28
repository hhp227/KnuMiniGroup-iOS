//
//  ProfileViewModel.swift
//  knu_minigroup
//
//  Android의 viewmodel.ProfileViewModel 대응 — 프로필 조회/학교 정보 동기화/사진 변경
//

import UIKit
import Combine

class ProfileViewModel {
    @Published private(set) var isLoading = false

    @Published private(set) var user: User?

    // 고른 뒤 아직 올리지 않은 사진
    @Published private(set) var image: UIImage?

    @Published private(set) var message: String?

    private let profileRepository = ProfileRepository()

    init() {
        user = profileRepository.user
    }

    func setImage(_ image: UIImage) {
        self.image = image
    }

    func sync() {
        guard !isLoading else {
            return
        }
        profileRepository.syncSchoolProfile { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let user):
                self?.isLoading = false
                self?.user = user
                self?.message = "학교 정보를 동기화했습니다."
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }

    func uploadImage() {
        guard !isLoading else {
            return
        }
        guard let image = image else {
            message = "이미지를 선택하세요."
            return
        }
        profileRepository.uploadProfileImage(image) { [weak self] result in
            switch result {
            case .loading:
                self?.isLoading = true
            case .success(let uid):
                // 사진을 바꿔도 URL은 그대로라 이미 떠 있는 화면과 캐시를 직접 바꿔 준다
                ImageLoader.shared.replace(image, for: EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: uid))
                self?.isLoading = false
                self?.image = nil
                self?.message = "수정되었습니다."
            case .failure(let error):
                self?.isLoading = false
                self?.message = error.localizedDescription
            }
        }
    }
}
