//
//  NativeAdRepository.swift
//  knu_minigroup
//
//  Android의 data.NativeAdRepository 대응
//

import Foundation
import GoogleMobileAds

class NativeAdRepository {
    private let nativeAdRemoteDataSource = NativeAdRemoteDataSource()

    func getNativeAd(callback: @escaping Callback<NativeAd>) {
        nativeAdRemoteDataSource.getNativeAd(callback: callback)
    }
}
