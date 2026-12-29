//
//  ProfileRepository.swift
//  knu_minigroup
//
//  Android의 data.ProfileRepository 대응 — 받아온 학교 정보를 로컬 사용자 정보에 반영한다
//

import UIKit

class ProfileRepository {
    private let profileRemoteDataSource = ProfileRemoteDataSource()

    private let authLocalDataSource = AuthLocalDataSource()

    var user: User? {
        return authLocalDataSource.user
    }

    // 학교에서 정보를 새로 받아온다. 최초 가입 직후와 프로필 화면의 동기화 버튼이 쓴다
    func syncSchoolProfile(callback: @escaping Callback<User>) {
        guard let password = authLocalDataSource.savedPassword, !password.isEmpty else {
            callback(.failure(AppError(message: "저장된 로그인 정보가 없습니다. 다시 로그인해주세요.")))
            return
        }
        profileRemoteDataSource.syncSchoolProfile(password: password) { result in
            self.storeProfile(result, callback: callback)
        }
    }

    // Firebase에 저장해 둔 학교 정보를 읽는다
    func getSchoolProfile(callback: @escaping Callback<User>) {
        guard let uid = user?.uid else {
            callback(.failure(AppError(message: "로그인이 필요합니다.")))
            return
        }
        profileRemoteDataSource.getSchoolProfile(uid: uid) { result in
            self.storeProfile(result, callback: callback)
        }
    }

    func getProfileVisibility(callback: @escaping Callback<ProfileVisibility>) {
        guard let uid = user?.uid else {
            callback(.failure(AppError(message: "로그인이 필요합니다.")))
            return
        }
        profileRemoteDataSource.getSchoolProfile(uid: uid) { result in
            switch result {
            case .loading:
                callback(.loading)
            case .success(let profile):
                callback(.success(ProfileVisibility(dictionary: profile)))
            case .failure(let error):
                callback(.failure(error))
            }
        }
    }

    func updateProfileVisibility(_ visibility: ProfileVisibility, callback: @escaping Callback<ProfileVisibility>) {
        guard let uid = user?.uid else {
            callback(.failure(AppError(message: "로그인이 필요합니다.")))
            return
        }
        profileRemoteDataSource.updateProfileVisibility(uid: uid, visibility: visibility, callback: callback)
    }

    func uploadProfileImage(_ image: UIImage, callback: @escaping Callback<String>) {
        guard let uid = user?.uid else {
            callback(.failure(AppError(message: "로그인 정보를 찾을 수 없습니다.")))
            return
        }
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            callback(.failure(AppError(message: "실패했습니다.")))
            return
        }
        profileRemoteDataSource.uploadProfileImage(uid: uid, imageData: imageData, callback: callback)
    }

    private func storeProfile(_ result: Resource<[String: Any]?>, callback: @escaping Callback<User>) {
        switch result {
        case .loading:
            callback(.loading)
        case .success(let profile):
            // 응답을 기다리는 사이 로그아웃했으면 저장하지 않는다
            guard var user = user else {
                callback(.failure(AppError(message: "로그인이 필요합니다.")))
                return
            }
            if let profile = profile {
                if let name = profile["name"] as? String, !name.isEmpty {
                    user.name = name
                }
                user.number = profile["userNumber"] as? String
                user.department = profile["department"] as? String
                user.grade = profile["grade"] as? String
                user.phoneNumber = profile["phoneNumber"] as? String
                authLocalDataSource.storeUser(user)
            }
            callback(.success(user))
        case .failure(let error):
            callback(.failure(error))
        }
    }
}
