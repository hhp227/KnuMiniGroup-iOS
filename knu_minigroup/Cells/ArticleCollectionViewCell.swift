//
//  ArticleTableViewCell.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/04/08.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  소식 탭 게시글 카드 — Android article_item.xml 대응 (코드 기반 동적 레이아웃)
//

import UIKit

class ArticleCollectionViewCell: UICollectionViewCell {
    private let cardContainerView = UIView()

    private let avatarImageView = UIImageView()

    private let titleLabel = UILabel()

    private let dateLabel = UILabel()

    private let contentLabel = UILabel()

    private let moreLabel = UILabel()

    private let articleImageView = UIImageView()

    // Android iv_video_preview 대응 — 유튜브 썸네일 가운데의 재생 표시
    private let playImageView = UIImageView(image: UIImage(named: "video_mark"))

    // Android ll_poll 대응 — 첨부한 투표의 제목과 요약. 투표는 상세 화면에서 한다
    private let pollContainerView = UIView()

    private let pollImageView = UIImageView(image: UIImage(systemName: "chart.bar"))

    private let pollQuestionLabel = UILabel()

    private let pollSummaryLabel = UILabel()

    private let dividerView = UIView()

    private let shareButton = UIButton(type: .system)

    private let replyButton = UIButton(type: .custom)

    private let actionDividerView = UIView()

    private var articleItem: ArticleItem?

    var onShareClick: ((UIView) -> Void)?

    var onReplyClick: (() -> Void)?

    // 이미지의 실제 비율을 알게 되어 카드 높이가 달라져야 할 때 불린다
    var onHeightChange: (() -> Void)?

    // 이미지 주소별 비율(높이 / 폭)
    private static var imageRatios = [String: CGFloat]()

    private static let defaultImageRatio: CGFloat = 9 / 16

    // Android article_item 치수: 상하 패딩 20, 좌우 패딩 15, 아바타 45, 내용 최대 4줄
    private static let verticalPadding: CGFloat = 20

    private static let horizontalPadding: CGFloat = 15

    private static let avatarSize: CGFloat = 45

    private static let contentFont = UIFont.systemFont(ofSize: 14)

    private static let contentMaxLines = 4

    private static let playIconSize: CGFloat = 100

    private static let pollHeight: CGFloat = 60

    private static let actionBarHeight: CGFloat = 36

    private var isConfigured = false

    override func awakeFromNib() {
        super.awakeFromNib()
        setupViews()
    }

    private func setupViews() {
        guard !isConfigured else {
            return
        }
        isConfigured = true
        // Android CardView(cornerRadius 4dp, elevation 3dp) 상당 — 카드는 콘텐츠 높이만큼만 그린다
        cardContainerView.backgroundColor = .systemBackground
        cardContainerView.layer.cornerRadius = 4
        cardContainerView.layer.masksToBounds = true
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 1.5)
        layer.shadowRadius = 2.0
        layer.shadowOpacity = 0.24
        layer.masksToBounds = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = Self.avatarSize / 2
        titleLabel.font = .boldSystemFont(ofSize: 15)
        dateLabel.font = .systemFont(ofSize: 13)
        dateLabel.textColor = .textTimestamp
        contentLabel.font = Self.contentFont
        contentLabel.numberOfLines = Self.contentMaxLines
        moreLabel.text = "     ...더보기"
        moreLabel.font = Self.contentFont
        moreLabel.textColor = .darkGray
        articleImageView.contentMode = .scaleAspectFill
        articleImageView.clipsToBounds = true
        articleImageView.backgroundColor = .systemGray3
        playImageView.contentMode = .scaleAspectFit
        pollContainerView.layer.borderWidth = 0.5
        pollContainerView.layer.borderColor = UIColor.systemGray3.cgColor
        pollContainerView.layer.cornerRadius = 4
        pollImageView.contentMode = .scaleAspectFit
        pollImageView.tintColor = .systemGray
        pollQuestionLabel.font = .boldSystemFont(ofSize: 14)
        pollSummaryLabel.font = .systemFont(ofSize: 13)
        pollSummaryLabel.textColor = .textTimestamp
        [pollImageView, pollQuestionLabel, pollSummaryLabel].forEach {
            pollContainerView.addSubview($0)
        }
        dividerView.backgroundColor = .systemGray4
        actionDividerView.backgroundColor = .systemGray4
        // Android ll_share/ll_reply: 하단 액션 바
        shareButton.setTitle("공유하기", for: .normal)
        shareButton.setTitleColor(.secondaryLabel, for: .normal)
        shareButton.titleLabel?.font = .systemFont(ofSize: 14)
        shareButton.addTarget(self, action: #selector(shareButtonTapped), for: .touchUpInside)
        replyButton.setTitleColor(.secondaryLabel, for: .normal)
        replyButton.titleLabel?.font = .systemFont(ofSize: 14)
        replyButton.addTarget(self, action: #selector(replyButtonTapped), for: .touchUpInside)
        contentView.addSubview(cardContainerView)
        [avatarImageView, titleLabel, dateLabel, contentLabel, moreLabel, articleImageView, playImageView, pollContainerView, dividerView, shareButton, replyButton, actionDividerView].forEach {
            cardContainerView.addSubview($0)
        }
    }

    @objc private func shareButtonTapped() {
        onShareClick?(shareButton)
    }

    @objc private func replyButtonTapped() {
        onReplyClick?()
    }

    func bind(_ item: ArticleItem) {
        setupViews()
        articleItem = item
        titleLabel.text = item.name != nil ? (item.title ?? "") + " - " + (item.name ?? "") : item.title
        dateLabel.text = DateUtil.getDateString(item.timestamp)
        contentLabel.text = item.content
        let replyCount = item.replyCount.flatMap { Int($0) } ?? 0

        replyButton.setTitle(replyCount > 0 ? "댓글 \(replyCount)" : "댓글", for: .normal)
        avatarImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: item.uid ?? ""), placeholder: UIImage(named: "user_image_view_circle"))
        if let imageUrl = item.thumbnail {
            articleImageView.isHidden = false
            articleImageView.loadImage(imageUrl, onLoaded: { [weak self] image in
                self?.updateImageRatio(image, for: imageUrl)
            })
        } else {
            articleImageView.isHidden = true
        }
        playImageView.isHidden = item.youtube?.thumbnail == nil
        pollContainerView.isHidden = item.poll == nil
        pollQuestionLabel.text = item.poll?.question
        pollSummaryLabel.text = item.poll?.summaryText
        setNeedsLayout()
    }

    private func updateImageRatio(_ image: UIImage, for imageUrl: String) {
        if Self.imageRatios[imageUrl] == nil, image.size.width > 0 {
            Self.imageRatios[imageUrl] = image.size.height / image.size.width
            setNeedsLayout()
            // 캐시된 이미지는 셀을 만드는 도중에 바로 오므로, 목록 레이아웃은 그 뒤에 갱신한다
            DispatchQueue.main.async { [weak self] in
                self?.onHeightChange?()
            }
        }
    }

    // sizeForItemAt(height(for:width:))과 동일한 수치로 프레임을 계산한다
    override func layoutSubviews() {
        super.layoutSubviews()
        let width = contentView.bounds.width
        let textLeading = Self.horizontalPadding + Self.avatarSize + 10
        var y = Self.verticalPadding

        avatarImageView.frame = CGRect(x: Self.horizontalPadding, y: y, width: Self.avatarSize, height: Self.avatarSize)
        titleLabel.frame = CGRect(x: textLeading, y: y + 2, width: width - textLeading - Self.horizontalPadding, height: 18)
        dateLabel.frame = CGRect(x: textLeading, y: y + 22, width: width - textLeading - Self.horizontalPadding, height: 16)
        y += Self.avatarSize
        if let content = articleItem?.content, !content.isEmpty {
            let (textHeight, isTruncated) = Self.contentTextHeight(content, width: width - Self.horizontalPadding * 2)

            y += 10
            contentLabel.isHidden = false
            contentLabel.frame = CGRect(x: Self.horizontalPadding, y: y, width: width - Self.horizontalPadding * 2, height: textHeight)
            y += textHeight + 5
            moreLabel.isHidden = !isTruncated
            if isTruncated {
                moreLabel.frame = CGRect(x: Self.horizontalPadding, y: y, width: width - Self.horizontalPadding * 2, height: Self.moreLineHeight)
                y += Self.moreLineHeight
            }
        } else {
            contentLabel.isHidden = true
            moreLabel.isHidden = true
        }
        if !articleImageView.isHidden {
            y += 10
            let imageHeight = Self.imageHeight(url: articleItem?.thumbnail, width: width)

            articleImageView.frame = CGRect(x: 0, y: y, width: width, height: imageHeight)
            playImageView.bounds = CGRect(x: 0, y: 0, width: Self.playIconSize, height: Self.playIconSize)
            playImageView.center = CGPoint(x: articleImageView.frame.midX, y: articleImageView.frame.midY)
            y += imageHeight
        }
        if articleItem?.poll != nil {
            let pollWidth = width - Self.horizontalPadding * 2

            y += 10
            pollContainerView.frame = CGRect(x: Self.horizontalPadding, y: y, width: pollWidth, height: Self.pollHeight)
            pollImageView.frame = CGRect(x: 12, y: 18, width: 24, height: 24)
            pollQuestionLabel.frame = CGRect(x: 46, y: 11, width: pollWidth - 58, height: 19)
            pollSummaryLabel.frame = CGRect(x: 46, y: 32, width: pollWidth - 58, height: 17)
            y += Self.pollHeight
        }
        y += Self.verticalPadding
        dividerView.frame = CGRect(x: 0, y: y, width: width, height: 0.5)
        y += 0.5
        shareButton.frame = CGRect(x: 0, y: y, width: width / 2, height: Self.actionBarHeight)
        actionDividerView.frame = CGRect(x: width / 2, y: y, width: 0.5, height: Self.actionBarHeight)
        replyButton.frame = CGRect(x: width / 2, y: y, width: width / 2, height: Self.actionBarHeight)
        // 마지막 셀의 하단 여백(safe area) 패딩과 무관하게 카드는 콘텐츠 끝까지만
        cardContainerView.frame = CGRect(x: 0, y: 0, width: width, height: y + Self.actionBarHeight)
        layer.shadowPath = UIBezierPath(roundedRect: cardContainerView.frame, cornerRadius: cardContainerView.layer.cornerRadius).cgPath
    }

    // 셀 전체 높이 — layoutSubviews와 동일 수식 유지
    static func height(for item: ArticleItem, width: CGFloat) -> CGFloat {
        var height = verticalPadding + avatarSize

        if let content = item.content, !content.isEmpty {
            let (textHeight, isTruncated) = contentTextHeight(content, width: width - horizontalPadding * 2)

            height += 10 + textHeight + 5
            if isTruncated {
                height += moreLineHeight
            }
        }
        if let thumbnail = item.thumbnail {
            height += 10 + imageHeight(url: thumbnail, width: width)
        }
        if item.poll != nil {
            height += 10 + pollHeight
        }
        return height + verticalPadding + 0.5 + actionBarHeight
    }

    // 내용 텍스트 높이(최대 4줄 캡)와 잘림 여부
    private static func contentTextHeight(_ content: String, width: CGFloat) -> (height: CGFloat, isTruncated: Bool) {
        let fullHeight = ceil((content as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: contentFont], context: nil).height)
        let maxHeight = ceil(contentFont.lineHeight * CGFloat(contentMaxLines))

        return (min(fullHeight, maxHeight), fullHeight > maxHeight)
    }

    private static var moreLineHeight: CGFloat {
        return ceil(contentFont.lineHeight)
    }

    // Android adjustViewBounds처럼 원본 비율로 보여준다. 불러오기 전에는 비율을 몰라 16:9로 둔다
    private static func imageHeight(url: String?, width: CGFloat) -> CGFloat {
        return floor(width * (url.flatMap { imageRatios[$0] } ?? defaultImageRatio))
    }
}
