//
//  MainFeedCells.swift
//  knu_minigroup
//
//  메인화면의 "새로운 소식"/"이런 모임은 어때요?" 섹션 — 코드 기반 UI
//  Android group_grid_feed, recent_article_item, group_grid_recommend 대응
//

import UIKit

// 섹션 타이틀 + (필요할 때만) 더보기 버튼
class MainSectionHeaderView: UICollectionReusableView {
    static let height: CGFloat = 44

    var onMore: (() -> Void)? {
        didSet {
            moreButton.isHidden = onMore == nil
        }
    }

    let titleLabel = UILabel()

    private let moreButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .boldSystemFont(ofSize: 16)
        titleLabel.textColor = .colorPrimary
        titleLabel.accessibilityTraits = .header
        moreButton.translatesAutoresizingMaskIntoConstraints = false
        moreButton.setTitle("더보기", for: .normal)
        moreButton.setTitleColor(.secondaryLabel, for: .normal)
        moreButton.titleLabel?.font = .systemFont(ofSize: 13)
        moreButton.isHidden = true
        moreButton.addTarget(self, action: #selector(moreButtonClick), for: .touchUpInside)
        addSubview(titleLabel)
        addSubview(moreButton)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 15),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: moreButton.leadingAnchor, constant: -8),
            moreButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            moreButton.topAnchor.constraint(equalTo: topAnchor),
            moreButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            moreButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 56)
        ])
    }

    @objc private func moreButtonClick() {
        onMore?()
    }
}

// 게시글들이 간격 없이 이어져 카드 한 장으로 보인다 — 첫 칸은 위, 마지막 칸은 아래 모서리만 둥글다
class RecentArticleCell: UICollectionViewCell {
    static let height: CGFloat = 104

    private let groupNameLabel = UILabel()

    private let dateLabel = UILabel()

    private let titleLabel = UILabel()

    private let contentLabel = UILabel()

    private let replyCountLabel = UILabel()

    private let thumbnailImageView = UIImageView()

    private let separatorView = UIView()

    private var isFirst = true

    private var isLast = true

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
        joinCard()
    }

    // 이웃한 칸과 맞닿는 쪽은 모서리를 펴고, 그림자가 이웃 칸 위로 번지지 않도록 잘라 낸다
    private func joinCard() {
        let shadowSpace: CGFloat = 10
        let topSpace = isFirst ? 0 : shadowSpace
        let bottomSpace = isLast ? 0 : shadowSpace
        let shadowRect = CGRect(x: 0, y: -topSpace, width: bounds.width, height: bounds.height + topSpace + bottomSpace)
        let maskLayer = CALayer()
        var maskedCorners: CACornerMask = []

        if isFirst {
            maskedCorners.formUnion([.layerMinXMinYCorner, .layerMaxXMinYCorner])
        }
        if isLast {
            maskedCorners.formUnion([.layerMinXMaxYCorner, .layerMaxXMaxYCorner])
        }
        contentView.layer.maskedCorners = maskedCorners
        layer.shadowPath = UIBezierPath(roundedRect: shadowRect, cornerRadius: contentView.layer.cornerRadius).cgPath
        maskLayer.backgroundColor = UIColor.black.cgColor
        maskLayer.frame = bounds.inset(by: UIEdgeInsets(top: isFirst ? -shadowSpace : 0, left: -shadowSpace, bottom: isLast ? -shadowSpace : 0, right: -shadowSpace))
        layer.mask = maskLayer
    }

    private func setupViews() {
        contentView.backgroundColor = .white
        setupLabel(groupNameLabel, font: .systemFont(ofSize: 12), color: .colorPrimary)
        setupLabel(dateLabel, font: .systemFont(ofSize: 12), color: .chatSenderName)
        setupLabel(titleLabel, font: .boldSystemFont(ofSize: 15), color: UIColor(white: 0.2, alpha: 1))
        setupLabel(contentLabel, font: .systemFont(ofSize: 13), color: UIColor(white: 0.4, alpha: 1))
        setupLabel(replyCountLabel, font: .systemFont(ofSize: 12), color: .chatSenderName)
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        thumbnailImageView.contentMode = .scaleAspectFill
        thumbnailImageView.clipsToBounds = true
        thumbnailImageView.layer.cornerRadius = 4
        thumbnailImageView.backgroundColor = .profileBg

        let topStackView = UIStackView(arrangedSubviews: [groupNameLabel, dateLabel])
        let textStackView = UIStackView(arrangedSubviews: [topStackView, titleLabel, contentLabel, replyCountLabel])
        let stackView = UIStackView(arrangedSubviews: [textStackView, thumbnailImageView])

        topStackView.spacing = 8
        textStackView.axis = .vertical
        textStackView.spacing = 3
        stackView.alignment = .center
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.translatesAutoresizingMaskIntoConstraints = false
        separatorView.backgroundColor = UIColor(white: 240 / 255, alpha: 1) // Android recent_article_item 구분선 #F0F0F0
        contentView.addSubview(stackView)
        contentView.addSubview(separatorView)
        NSLayoutConstraint.activate([
            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            separatorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            separatorView.heightAnchor.constraint(equalToConstant: 1),
            thumbnailImageView.widthAnchor.constraint(equalToConstant: 60),
            thumbnailImageView.heightAnchor.constraint(equalToConstant: 60),
            stackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            stackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            stackView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    private func setupLabel(_ label: UILabel, font: UIFont, color: UIColor) {
        label.font = font
        label.textColor = color
        label.numberOfLines = 1
    }

    func bind(_ item: RecentArticleItem, isFirst: Bool, isLast: Bool) {
        let replyCount = Int(item.article.replyCount ?? "") ?? 0
        let thumbnail = item.article.thumbnail

        self.isFirst = isFirst
        self.isLast = isLast
        separatorView.isHidden = isLast
        setNeedsLayout()
        groupNameLabel.text = item.group.name
        dateLabel.text = item.article.date
        titleLabel.text = item.article.title
        contentLabel.text = item.article.content
        contentLabel.isHidden = item.article.content?.isEmpty ?? true
        replyCountLabel.text = replyCount > 0 ? "댓글 \(replyCount)" : "댓글"
        thumbnailImageView.isHidden = thumbnail == nil
        thumbnailImageView.loadImage(thumbnail)
        accessibilityLabel = [groupNameLabel.text, titleLabel.text, dateLabel.text, replyCountLabel.text].compactMap { $0 }.joined(separator: ", ")
    }
}

// 추천 모임 카드 페이저 — 메인 컬렉션뷰의 한 칸을 통째로 차지한다
class RecommendedGroupListCell: UICollectionViewCell {
    static let height: CGFloat = GroupCardPagerView.height

    var onSelect: ((Int) -> Void)?

    private let pagerView = GroupCardPagerView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        pagerView.translatesAutoresizingMaskIntoConstraints = false
        pagerView.onSelect = { [weak self] index in
            self?.onSelect?(index)
        }
        contentView.addSubview(pagerView)
        NSLayoutConstraint.activate([
            pagerView.topAnchor.constraint(equalTo: contentView.topAnchor),
            pagerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            pagerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            pagerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor)
        ])
    }

    func bind(_ items: [GroupItem]) {
        pagerView.items = items
    }
}
