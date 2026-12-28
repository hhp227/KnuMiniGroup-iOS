//
//  NativeAdCollectionViewCell.swift
//  knu_minigroup
//
//  Android group_grid_ad.xml 대응 — 가입한 그룹이 홀수일 때 마지막 칸을 채우는 네이티브 광고
//

import UIKit
import GoogleMobileAds

class NativeAdCollectionViewCell: UICollectionViewCell {
    private let nativeAdView = GroupNativeAdView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        cardView()
    }

    private func setupViews() {
        contentView.backgroundColor = .white
        nativeAdView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(nativeAdView)
        NSLayoutConstraint.activate([
            nativeAdView.topAnchor.constraint(equalTo: contentView.topAnchor),
            nativeAdView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            nativeAdView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            nativeAdView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }

    func bind(_ nativeAd: NativeAd?, rootViewController: UIViewController) {
        nativeAd?.rootViewController = rootViewController
        nativeAdView.bind(nativeAd)
    }
}

class GroupNativeAdView: NativeAdView {
    private let adMediaView = MediaView()

    private let attributionLabel = UILabel()

    private let headlineLabel = UILabel()

    private let advertiserLabel = UILabel()

    private let bodyLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        let textStackView = UIStackView(arrangedSubviews: [headlineLabel, advertiserLabel, bodyLabel])

        clipsToBounds = true
        adMediaView.translatesAutoresizingMaskIntoConstraints = false
        adMediaView.contentMode = .scaleAspectFill
        adMediaView.clipsToBounds = true
        adMediaView.backgroundColor = UIColor(white: 238 / 255, alpha: 1)
        attributionLabel.translatesAutoresizingMaskIntoConstraints = false
        attributionLabel.text = "광고"
        attributionLabel.font = .systemFont(ofSize: 12)
        attributionLabel.textColor = .white
        attributionLabel.backgroundColor = UIColor(red: 1, green: 204 / 255, blue: 102 / 255, alpha: 1)
        headlineLabel.font = .boldSystemFont(ofSize: 11)
        headlineLabel.textColor = .blue
        headlineLabel.numberOfLines = 2
        advertiserLabel.font = .boldSystemFont(ofSize: 9)
        advertiserLabel.textColor = .darkGray
        bodyLabel.font = .systemFont(ofSize: 8)
        bodyLabel.textColor = .darkGray
        bodyLabel.numberOfLines = 3
        textStackView.translatesAutoresizingMaskIntoConstraints = false
        textStackView.axis = .vertical
        textStackView.spacing = 1
        addSubview(adMediaView)
        addSubview(attributionLabel)
        addSubview(textStackView)
        NSLayoutConstraint.activate([
            adMediaView.topAnchor.constraint(equalTo: topAnchor),
            adMediaView.leadingAnchor.constraint(equalTo: leadingAnchor),
            adMediaView.trailingAnchor.constraint(equalTo: trailingAnchor),
            adMediaView.heightAnchor.constraint(equalToConstant: 100),
            attributionLabel.topAnchor.constraint(equalTo: topAnchor),
            attributionLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            textStackView.topAnchor.constraint(equalTo: adMediaView.bottomAnchor, constant: 3),
            textStackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            textStackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            textStackView.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor)
        ])
        mediaView = adMediaView
        headlineView = headlineLabel
        advertiserView = advertiserLabel
        bodyView = bodyLabel
    }

    // 광고가 없으면(불러오는 중이거나 실패) 줄이 채워지도록 빈 칸을 그대로 보여준다
    func bind(_ nativeAd: NativeAd?) {
        guard let nativeAd = nativeAd, nativeAd !== self.nativeAd else {
            return
        }
        headlineLabel.text = nativeAd.headline
        adMediaView.mediaContent = nativeAd.mediaContent
        bodyLabel.text = nativeAd.body
        advertiserLabel.text = nativeAd.advertiser
        advertiserLabel.isHidden = nativeAd.advertiser == nil
        // 마지막에 넣어야 위에서 채운 뷰에 클릭과 노출이 연결된다
        self.nativeAd = nativeAd
    }
}
