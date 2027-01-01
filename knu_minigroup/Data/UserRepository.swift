//
//  UserRepository.swift
//  knu_minigroup
//
//  Android의 data.UserRepository 대응
//

import Foundation

class UserRepository {
    private let userRemoteDataSource: UserRemoteDataSource

    init(groupKey: String? = nil) {
        self.userRemoteDataSource = UserRemoteDataSource(groupKey: groupKey)
    }

    var isStopRequestMore: Bool {
        return userRemoteDataSource.isStopRequestMore
    }

    func resetPaging() {
        userRemoteDataSource.resetPaging()
    }

    func getManagedMemberList(callback: @escaping Callback<[MemberItem]>) {
        userRemoteDataSource.getManagedMemberList(callback: callback)
    }

    func approveMember(uid: String, callback: @escaping Callback<Bool>) {
        userRemoteDataSource.approveMember(uid: uid, callback: callback)
    }

    func rejectMember(uid: String, callback: @escaping Callback<Bool>) {
        userRemoteDataSource.rejectMember(uid: uid, callback: callback)
    }

    func getMemberInfo(uid: String, callback: @escaping Callback<MemberItem>) {
        userRemoteDataSource.getMemberInfo(uid: uid, callback: callback)
    }

    func getUserName(uid: String, callback: @escaping Callback<String?>) {
        userRemoteDataSource.getUserName(uid: uid, callback: callback)
    }

    func getUserList(limit: Int, callback: @escaping Callback<[(key: String, value: MemberItem)]>) {
        userRemoteDataSource.getUserList(limit: limit, callback: callback)
    }
}
