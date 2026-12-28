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

class RecentArticleCell: UICollectionViewCell {
    static let height: CGFloat = 104

    private let groupNameLabel = UILabel()

    private let dateLabel = UILabel()

    private let titleLabel = UILabel()

    private let contentLabel = UILabel()

    private let replyCountLabel = UILabel()

    private let thumbnailImageView = UIImageView()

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
        contentView.addSubview(stackView)
        NSLayoutConstraint.activate([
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

    func bind(_ item: RecentArticleItem) {
        let replyCount = Int(item.article.replyCount ?? "") ?? 0
        // 게시글 목록과 같이 유튜브 썸네일을 첫 이미지보다 우선한다
        let thumbnail = item.article.youtube?.thumbnail ?? item.article.images.first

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
