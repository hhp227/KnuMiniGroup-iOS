//
//  ProfileRemoteDataSource.swift
//  knu_minigroup
//
//  Android의 data.remote.ProfileRemoteDataSource 대응 — 학교 정보 동기화(Cloud Function)와 프로필 사진
//

import Foundation
import FirebaseDatabase
import FirebaseFunctions
import FirebaseStorage

class ProfileRemoteDataSource {
    private static let functionsRegion = "asia-northeast3"

    // 서버가 학교에서 정보를 받아 Users/{uid}에 저장하고 저장한 값을 돌려준다
    func syncSchoolProfile(password: String, callback: @escaping Callback<[String: Any]?>) {
        let callable = Functions.functions(region: ProfileRemoteDataSource.functionsRegion).httpsCallable("syncSchoolProfile")

        callable.timeoutInterval = 35
        callback(.loading)
        callable.call(["password": password]) { result, error in
            if let error = error {
                callback(.failure(error))
            } else {
                callback(.success(result?.data as? [String: Any]))
            }
        }
    }

    func getSchoolProfile(uid: String, callback: @escaping Callback<[String: Any]?>) {
        callback(.loading)
        Database.database().reference(withPath: "Users").child(uid).getData { error, dataSnapshot in
            if let error = error {
                callback(.failure(error))
            } else {
                callback(.success(dataSnapshot?.value as? [String: Any]))
            }
        }
    }

    func updateProfileVisibility(uid: String, visibility: ProfileVisibility, callback: @escaping Callback<ProfileVisibility>) {
        callback(.loading)
        Database.database().reference(withPath: "Users").child(uid).updateChildValues(visibility.toMap()) { error, _ in
            if let error = error {
                callback(.failure(error))
            } else {
                callback(.success(visibility))
            }
        }
    }

    // 표시 쪽은 uid로 URL을 조립하므로(EndPoint.USER_IMAGE) 경로를 uid로 고정하고 덮어쓴다
    func uploadProfileImage(uid: String, imageData: Data, callback: @escaping Callback<String>) {
        let metadata = StorageMetadata()

        metadata.contentType = "image/jpeg"
        callback(.loading)
        Storage.storage().reference(withPath: EndPoint.STORAGE_PROFILE_IMAGE_PATH).child(uid + ".jpg").putData(imageData, metadata: metadata) { _, error in
            DispatchQueue.main.async {
                if let error = error {
                    callback(.failure(error))
                } else {
                    callback(.success(uid))
                }
            }
        }
    }
}
