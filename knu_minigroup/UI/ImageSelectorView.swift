//
//  ImageSelectorView.swift
//  knu_minigroup
//
//  채팅 입력창 아래, 키보드 자리에 펼치는 사진 선택 칸 (Android activity_chat의 rv_local_image 대응)
//

import Photos
import UIKit

class ImageSelectorView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private static let columnCount: CGFloat = 3

    private static let spacing: CGFloat = 4

    var onSelect: ((PHAsset) -> Void)?

    var images: PHFetchResult<PHAsset>? {
        didSet {
            collectionView.reloadData()
        }
    }

    var selectedImage: PHAsset? {
        didSet {
            for case let cell as LocalImageCell in collectionView.visibleCells {
                cell.setImageSelected(cell.asset != nil && cell.asset == selectedImage)
            }
        }
    }

    private let collectionView = UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewFlowLayout())

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        backgroundColor = .secondarySystemBackground
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.alwaysBounceVertical = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(LocalImageCell.self, forCellWithReuseIdentifier: "localImageCell")
        addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        return images?.count ?? 0
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "localImageCell", for: indexPath)

        if let cell = cell as? LocalImageCell, let asset = images?.object(at: indexPath.item) {
            cell.configure(asset: asset, isSelected: asset == selectedImage)
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if let asset = images?.object(at: indexPath.item) {
            onSelect?(asset)
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let width = floor((collectionView.bounds.width - Self.spacing * (Self.columnCount + 1)) / Self.columnCount)

        return CGSize(width: max(1, width), height: max(1, width))
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, insetForSectionAt section: Int) -> UIEdgeInsets {
        return UIEdgeInsets(top: Self.spacing, left: Self.spacing, bottom: Self.spacing, right: Self.spacing)
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumLineSpacingForSectionAt section: Int) -> CGFloat {
        return Self.spacing
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, minimumInteritemSpacingForSectionAt section: Int) -> CGFloat {
        return Self.spacing
    }
}

private class LocalImageCell: UICollectionViewCell {
    private(set) var asset: PHAsset?

    private let imageView = UIImageView()

    private let checkImageView = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))

    private var requestId: PHImageRequestID?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.backgroundColor = UIColor.gray.withAlphaComponent(0.25)
        imageView.layer.cornerRadius = 8
        imageView.layer.borderColor = UIColor.colorPrimary.cgColor
        checkImageView.translatesAutoresizingMaskIntoConstraints = false
        checkImageView.tintColor = .colorPrimary
        checkImageView.backgroundColor = .white
        checkImageView.layer.cornerRadius = 11
        checkImageView.clipsToBounds = true
        contentView.addSubview(imageView)
        contentView.addSubview(checkImageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            checkImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            checkImageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -6),
            checkImageView.widthAnchor.constraint(equalToConstant: 22),
            checkImageView.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        if let requestId = requestId {
            PHImageManager.default().cancelImageRequest(requestId)
        }
        requestId = nil
        asset = nil
        imageView.image = nil
    }

    func configure(asset: PHAsset, isSelected: Bool) {
        let options = PHImageRequestOptions()

        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        self.asset = asset
        setImageSelected(isSelected)
        requestId = PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: 360, height: 360), contentMode: .aspectFill, options: options) { [weak self] image, _ in
            if let image = image, self?.asset == asset {
                self?.imageView.image = image
            }
        }
    }

    func setImageSelected(_ isSelected: Bool) {
        imageView.layer.borderWidth = isSelected ? 2 : 0
        checkImageView.isHidden = !isSelected
    }
}
