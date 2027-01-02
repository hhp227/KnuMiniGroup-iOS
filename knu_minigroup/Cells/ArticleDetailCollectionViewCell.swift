//
//  ArticleDetailCollectionViewCell.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/05/31.
//  Copyright © 2021 홍희표. All rights reserved.
//
//  게시글 상세 헤더 셀 — Android article_detail.xml 대응 (코드 기반 동적 레이아웃)
//  본문 링크 클릭 가능, 첨부 이미지와 유튜브 영상은 전부 세로로 나열
//

import UIKit

class ArticleDetailCollectionViewCell: UICollectionViewCell {
    var articleItem: ArticleItem?

    let avatarImageView = UIImageView()

    let dateLabel = UILabel()

    let titleLabel = UILabel()

    let contentTextView = UITextView()

    // 첨부 이미지를 받으면 URL과 함께 알려준다
    var onImageLoaded: ((String, UIImage) -> Void)?

    private var articleImageViews = [UIImageView]()

    // 이미지 URL별 세로/가로 비율. 아직 받지 못한 이미지는 없다
    private var imageRatios = [String: CGFloat]()

    // 화면이 하나만 만들어 넘겨준다. 셀이 다시 만들어져도 재생이 끊기지 않는다
    private var youTubePlayerView: YouTubePlayerView?

    // 영상과 마찬가지로 화면이 하나만 만들어 넘겨준다. 셀이 다시 만들어져도 고르던 항목이 남는다
    private var pollView: PollView?

    private let separatorView = UIView()

    private var isConfigured = false

    // Android article_detail.xml: 마진 10 + 패딩 5 = 15, 아바타 45, 본문 위 10/아래 5, 이미지 위 10
    private static let horizontalInset: CGFloat = 15

    // 이미지를 받기 전의 자리와 유튜브 영상에 쓰는 비율
    private static let defaultRatio: CGFloat = 9 / 16

    private static let contentFont = UIFont.systemFont(ofSize: 14)

    override func awakeFromNib() {
        super.awakeFromNib()
        setupViews()
    }

    private func setupViews() {
        guard !isConfigured else {
            return
        }
        isConfigured = true

        contentView.subviews.forEach { $0.removeFromSuperview() }
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 22.5
        titleLabel.font = .boldSystemFont(ofSize: 15)
        titleLabel.numberOfLines = 1
        dateLabel.font = .systemFont(ofSize: 13)
        dateLabel.textColor = .textTimestamp
        // Android tv_content: autoLink="web" — 링크 클릭 가능한 UITextView 사용
        contentTextView.font = Self.contentFont
        contentTextView.isEditable = false
        contentTextView.isSelectable = true
        contentTextView.isScrollEnabled = false
        contentTextView.dataDetectorTypes = [.link]
        contentTextView.textContainerInset = .zero
        contentTextView.textContainer.lineFragmentPadding = 0
        contentTextView.backgroundColor = .clear
        // 게시글과 댓글 목록 사이 구분선 (Android ListView divider 대응)
        separatorView.backgroundColor = .systemGray4
        contentView.addSubview(avatarImageView)
        contentView.addSubview(titleLabel)
        contentView.addSubview(dateLabel)
        contentView.addSubview(contentTextView)
        contentView.addSubview(separatorView)
    }

    func bind(_ articleItem: ArticleItem, imageRatios: [String: CGFloat], youTubePlayerView: YouTubePlayerView, pollView: PollView) {
        setupViews()
        self.articleItem = articleItem
        self.imageRatios = imageRatios

        titleLabel.text = (articleItem.title ?? "") + " - " + (articleItem.name ?? "")
        dateLabel.text = articleItem.date
        contentTextView.text = articleItem.content
        avatarImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: articleItem.uid ?? ""), placeholder: UIImage(named: "user_image_view_circle"))
        // Android ll_image(imageList 바인딩): 첨부 이미지 전부 세로 나열 — 이미지 뷰 재사용/증설
        while articleImageViews.count < articleItem.images.count {
            let imageView = UIImageView()

            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.backgroundColor = .systemGray5
            articleImageViews.append(imageView)
            contentView.addSubview(imageView)
        }
        for (index, imageView) in articleImageViews.enumerated() {
            imageView.isHidden = index >= articleItem.images.count
            if index < articleItem.images.count {
                let urlString = articleItem.images[index]

                imageView.loadImage(urlString, onLoaded: { [weak self] image in
                    self?.imageRatios[urlString] = Self.ratio(of: image)
                    self?.setNeedsLayout()
                    self?.onImageLoaded?(urlString, image)
                })
            }
        }
        if let videoId = articleItem.youtube?.videoId {
            self.youTubePlayerView = youTubePlayerView
            contentView.addSubview(youTubePlayerView)
            youTubePlayerView.load(videoId: videoId)
        } else {
            self.youTubePlayerView = nil
            youTubePlayerView.removeFromSuperview()
        }
        self.pollView = pollView
        contentView.addSubview(pollView)
        setNeedsLayout()
    }

    // height(for:width:imageRatios:pollView:)와 동일한 수치로 프레임을 계산한다
    override func layoutSubviews() {
        super.layoutSubviews()
        let width = contentView.bounds.width
        let textLeading = Self.horizontalInset + 45 + 10
        var y: CGFloat = 10

        avatarImageView.frame = CGRect(x: Self.horizontalInset, y: y, width: 45, height: 45)
        titleLabel.frame = CGRect(x: textLeading, y: y + 2, width: width - textLeading - Self.horizontalInset, height: 18)
        dateLabel.frame = CGRect(x: textLeading, y: y + 24, width: width - textLeading - Self.horizontalInset, height: 16)
        y += 45
        if let content = articleItem?.content, !content.isEmpty {
            let textHeight = Self.textHeight(content, width: width - Self.horizontalInset * 2)

            y += 10
            contentTextView.isHidden = false
            contentTextView.frame = CGRect(x: Self.horizontalInset, y: y, width: width - Self.horizontalInset * 2, height: textHeight)
            y += textHeight + 5
        } else {
            contentTextView.isHidden = true
        }
        for attachment in attachments {
            let attachmentHeight = Self.attachmentHeight(width: width, ratio: attachment.ratio)

            y += 10
            attachment.view.frame = CGRect(x: Self.horizontalInset, y: y, width: width - Self.horizontalInset * 2, height: attachmentHeight)
            y += attachmentHeight
        }
        if let pollView = pollView, pollView.superview === contentView {
            let pollWidth = width - Self.horizontalInset * 2
            let pollHeight = pollView.height(for: pollWidth)

            if pollHeight > 0 {
                y += 10
            }
            pollView.frame = CGRect(x: Self.horizontalInset, y: y, width: pollWidth, height: pollHeight)
        }
        separatorView.frame = CGRect(x: 0, y: contentView.bounds.height - 0.5, width: width, height: 0.5)
    }

    // 유튜브 영상은 글을 쓸 때 정한 위치(앞에 놓이는 이미지 수)에 둔다. 이미지가 줄어 위치가 이미지 수를 넘으면 맨 뒤에 둔다
    private var attachments: [(view: UIView, ratio: CGFloat)] {
        var attachments: [(view: UIView, ratio: CGFloat)] = zip(articleImageViews, articleItem?.images ?? []).map { imageView, urlString in
            (view: imageView, ratio: imageRatios[urlString] ?? Self.defaultRatio)
        }

        if let youTubePlayerView = youTubePlayerView {
            attachments.insert((view: youTubePlayerView, ratio: Self.defaultRatio), at: min(max(articleItem?.youtube?.position ?? 0, 0), attachments.count))
        }
        return attachments
    }

    // 셀 전체 높이 — layoutSubviews와 동일 수식 유지
    static func height(for item: ArticleItem, width: CGFloat, imageRatios: [String: CGFloat], pollView: PollView) -> CGFloat {
        var height: CGFloat = 10 + 45

        if let content = item.content, !content.isEmpty {
            height += 10 + textHeight(content, width: width - horizontalInset * 2) + 5
        }
        for urlString in item.images {
            height += 10 + attachmentHeight(width: width, ratio: imageRatios[urlString] ?? defaultRatio)
        }
        if item.youtube?.videoId != nil {
            height += 10 + attachmentHeight(width: width, ratio: defaultRatio)
        }
        let pollHeight = pollView.height(for: width - horizontalInset * 2)

        if pollHeight > 0 {
            height += 10 + pollHeight
        }
        return height + 12
    }

    private static func textHeight(_ text: String, width: CGFloat) -> CGFloat {
        return ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: contentFont], context: nil).height)
    }

    // Android adjustViewBounds 대응 — 폭은 화면에 맞추고 높이는 원본 비율을 따른다
    static func ratio(of image: UIImage) -> CGFloat {
        return image.size.width > 0 && image.size.height > 0 ? image.size.height / image.size.width : defaultRatio
    }

    private static func attachmentHeight(width: CGFloat, ratio: CGFloat) -> CGFloat {
        return floor(max(0, width - horizontalInset * 2) * ratio)
    }
}
