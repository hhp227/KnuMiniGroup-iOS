//
//  NotificationTableViewCell.swift
//  knu_minigroup
//
//  Android의 notification_item.xml 대응 — 아이콘 48 + 제목/시간 + 내용 2줄 + 안 읽음 점
//

import UIKit

class NotificationTableViewCell: UITableViewCell {
    private let iconLabel = UILabel()

    private let titleLabel = UILabel()

    private let timeLabel = UILabel()

    private let bodyLabel = UILabel()

    private let unreadView = UIView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        iconLabel.font = .systemFont(ofSize: 20)
        iconLabel.textAlignment = .center
        iconLabel.layer.cornerRadius = 24
        iconLabel.clipsToBounds = true
        iconLabel.isAccessibilityElement = false
        titleLabel.font = .boldSystemFont(ofSize: 14)
        titleLabel.textColor = UIColor(white: 0.2, alpha: 1)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        timeLabel.font = .systemFont(ofSize: 12)
        timeLabel.textColor = .gray
        timeLabel.setContentHuggingPriority(.required, for: .horizontal)
        bodyLabel.font = .systemFont(ofSize: 14)
        bodyLabel.textColor = UIColor(white: 0.4, alpha: 1)
        bodyLabel.numberOfLines = 2
        unreadView.backgroundColor = UIColor(red: 1, green: 0.294, blue: 0.506, alpha: 1) // #FF4B81
        unreadView.layer.cornerRadius = 4
        [iconLabel, titleLabel, timeLabel, bodyLabel, unreadView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview($0)
        }
        NSLayoutConstraint.activate([
            iconLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            iconLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            iconLabel.widthAnchor.constraint(equalToConstant: 48),
            iconLabel.heightAnchor.constraint(equalToConstant: 48),
            iconLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -16),
            titleLabel.topAnchor.constraint(equalTo: iconLabel.topAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: iconLabel.trailingAnchor, constant: 16),
            timeLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),
            timeLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            timeLabel.firstBaselineAnchor.constraint(equalTo: titleLabel.firstBaselineAnchor),
            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            bodyLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            bodyLabel.trailingAnchor.constraint(equalTo: unreadView.leadingAnchor, constant: -8),
            bodyLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor, constant: -16),
            unreadView.topAnchor.constraint(equalTo: timeLabel.bottomAnchor, constant: 8),
            unreadView.trailingAnchor.constraint(equalTo: timeLabel.trailingAnchor),
            unreadView.widthAnchor.constraint(equalToConstant: 8),
            unreadView.heightAnchor.constraint(equalToConstant: 8)
        ])
    }

    func bind(_ notificationItem: NotificationItem) {
        let isChat = notificationItem.type == NotificationItem.typeChat

        iconLabel.text = isChat ? "💬" : "📝"
        iconLabel.backgroundColor = (isChat ? UIColor.systemBlue : UIColor.systemOrange).withAlphaComponent(0.1)
        titleLabel.text = notificationItem.title
        timeLabel.text = DateUtil.getPeriodTime(notificationItem.timestamp)
        bodyLabel.text = notificationItem.body
        unreadView.isHidden = notificationItem.read
        backgroundColor = notificationItem.read ? .white : UIColor(red: 1, green: 0.984, blue: 0.988, alpha: 1) // #FFFBFC
        accessibilityValue = notificationItem.read ? nil : "읽지 않음"
    }
}
