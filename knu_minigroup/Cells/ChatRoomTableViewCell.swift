//
//  ChatRoomTableViewCell.swift
//  knu_minigroup
//
//  Android의 chat_room_item.xml 대응 — 이미지 48(그룹은 둥근 사각형, 1:1은 원형) + 이름/시간 + 마지막 메시지
//

import UIKit

class ChatRoomTableViewCell: UITableViewCell {
    private let roomImageView = UIImageView()

    private let nameLabel = UILabel()

    private let timeLabel = UILabel()

    private let messageLabel = UILabel()

    private let unreadCountLabel = UILabel()

    private var unreadCountWidthConstraint: NSLayoutConstraint!

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        backgroundColor = .white
        roomImageView.contentMode = .scaleAspectFill
        roomImageView.clipsToBounds = true
        nameLabel.font = .boldSystemFont(ofSize: 15)
        nameLabel.textColor = UIColor(white: 0.2, alpha: 1)
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        timeLabel.font = .systemFont(ofSize: 12)
        timeLabel.textColor = .gray
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        messageLabel.font = .systemFont(ofSize: 14)
        messageLabel.textColor = UIColor(white: 0.4, alpha: 1)
        unreadCountLabel.font = .boldSystemFont(ofSize: 11)
        unreadCountLabel.textColor = .white
        unreadCountLabel.textAlignment = .center
        unreadCountLabel.backgroundColor = .colorPrimary
        unreadCountLabel.layer.cornerRadius = 10
        unreadCountLabel.clipsToBounds = true
        [roomImageView, nameLabel, timeLabel, messageLabel, unreadCountLabel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        unreadCountWidthConstraint = unreadCountLabel.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            roomImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            roomImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            roomImageView.widthAnchor.constraint(equalToConstant: 48),
            roomImageView.heightAnchor.constraint(equalToConstant: 48),
            roomImageView.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -16),
            nameLabel.topAnchor.constraint(equalTo: roomImageView.topAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: roomImageView.trailingAnchor, constant: 16),
            timeLabel.leadingAnchor.constraint(greaterThanOrEqualTo: nameLabel.trailingAnchor, constant: 8),
            timeLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            timeLabel.firstBaselineAnchor.constraint(equalTo: nameLabel.firstBaselineAnchor),
            messageLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            messageLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            messageLabel.trailingAnchor.constraint(equalTo: unreadCountLabel.leadingAnchor, constant: -8),
            unreadCountLabel.trailingAnchor.constraint(equalTo: timeLabel.trailingAnchor),
            unreadCountLabel.centerYAnchor.constraint(equalTo: messageLabel.centerYAnchor),
            unreadCountLabel.heightAnchor.constraint(equalToConstant: 20),
            unreadCountWidthConstraint,
            messageLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -16)
        ])
    }

    func bind(_ chatRoomItem: ChatRoomItem) {
        if chatRoomItem.isGroupChat {
            roomImageView.layer.cornerRadius = 8
            roomImageView.loadImage(chatRoomItem.image, emptyImage: UIImage(named: "knu_minigroup"))
        } else {
            roomImageView.layer.cornerRadius = 24
            roomImageView.loadImage(EndPoint.USER_IMAGE.replacingOccurrences(of: "{UID}", with: chatRoomItem.receiver), placeholder: UIImage(named: "user_image_view_circle"))
        }
        nameLabel.text = chatRoomItem.name
        timeLabel.text = chatRoomItem.timestamp > 0 ? DateUtil.getPeriodTime(chatRoomItem.timestamp) : nil
        unreadCountLabel.text = chatRoomItem.unreadCount > 99 ? "99+" : String(chatRoomItem.unreadCount)
        unreadCountWidthConstraint.constant = chatRoomItem.unreadCount > 0 ? max(20, unreadCountLabel.intrinsicContentSize.width + 12) : 0
        messageLabel.text = chatRoomItem.message ?? "아직 메시지가 없습니다."
    }
}
