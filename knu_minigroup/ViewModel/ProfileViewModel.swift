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

    // 아직 읽지 못했으면 nil이고, 이때는 설정을 바꿀 수 없다
    @Published private(set) var visibility: ProfileVisibility?

    @Published private(set) var message: String?

    private let profileRepository: ProfileRepository

    init(profileRepository: ProfileRepository) {
        self.profileRepository = profileRepository
        user = profileRepository.user
        fetchVisibility()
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

    func setDepartmentPublic(_ isPublic: Bool) {
        if var visibility = visibility {
            visibility.isDepartmentPublic = isPublic
            updateVisibility(visibility)
        }
    }

    func setUserNumberPublic(_ isPublic: Bool) {
        if var visibility = visibility {
            visibility.isUserNumberPublic = isPublic
            updateVisibility(visibility)
        }
    }

    private func fetchVisibility() {
        profileRepository.getProfileVisibility { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .loading:
                    break
                case .success(let visibility):
                    self?.visibility = visibility
                case .failure:
                    self?.visibility = nil
                    self?.message = "공개 설정을 불러오지 못했습니다."
                }
            }
        }
    }

    // 먼저 화면에 반영하고, 저장하지 못하면 저장되어 있는 값을 다시 읽어 되돌린다
    private func updateVisibility(_ visibility: ProfileVisibility) {
        self.visibility = visibility
        profileRepository.updateProfileVisibility(visibility) { [weak self] result in
            if case .failure = result {
                self?.message = "공개 설정을 저장하지 못했습니다."
                self?.fetchVisibility()
            }
        }
    }
}
