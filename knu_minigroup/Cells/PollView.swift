//
//  PollView.swift
//  knu_minigroup
//
//  Android의 ui.PollView 대응 — 게시글 상세의 투표.
//  항목을 고르고 버튼을 눌러야 투표되며, 이미 투표한 항목을 고른 상태에서는 버튼이 투표 취소가 된다.
//

import UIKit

class PollView: UIView {
    // 값이 nil이면 투표 취소
    var onVote: ((Int?) -> Void)?

    var onVotersClick: ((Int) -> Void)?

    private let stackView = UIStackView()

    private var pollItem: PollItem?

    private var myVote: Int?

    private var selectedIndex: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupViews()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    private func setupViews() {
        backgroundColor = .systemBackground
        layer.borderWidth = 0.5
        layer.borderColor = UIColor.systemGray3.cgColor
        layer.cornerRadius = 4
        isHidden = true
        stackView.axis = .vertical
        stackView.spacing = 10
        stackView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stackView)
        let bottomConstraint = stackView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)

        // 높이가 정해지기 전에는 프레임이 0이라 제약끼리 부딪히지 않게 한다
        bottomConstraint.priority = .defaultHigh
        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            bottomConstraint
        ])
    }

    func setPoll(_ pollItem: PollItem?, uid: String?) {
        let newVote = pollItem?.vote(of: uid)
        let isSamePoll = self.pollItem != nil && self.pollItem?.createdAt == pollItem?.createdAt

        // 다른 사람의 투표로 갱신될 때는 아직 보내지 않은 내 선택을 지우지 않는다
        if !isSamePoll || newVote != myVote || (selectedIndex ?? 0) >= (pollItem?.options.count ?? 0) {
            selectedIndex = newVote
        }
        myVote = newVote
        self.pollItem = pollItem

        render()
    }

    // 투표에 실패하면 갱신이 오지 않으므로 버튼을 다시 누를 수 있게 한다
    func reset() {
        render()
    }

    func height(for width: CGFloat) -> CGFloat {
        guard pollItem != nil else {
            return 0
        }
        return ceil(stackView.systemLayoutSizeFitting(
            CGSize(width: max(0, width - 24), height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height) + 24
    }

    private func render() {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        isHidden = pollItem == nil
        if let pollItem = pollItem {
            let questionLabel = UILabel()

            questionLabel.text = pollItem.question
            questionLabel.font = .boldSystemFont(ofSize: 15)
            questionLabel.numberOfLines = 0
            stackView.addArrangedSubview(questionLabel)
            for index in pollItem.options.indices {
                stackView.addArrangedSubview(makeOptionView(pollItem, index: index))
            }
            stackView.addArrangedSubview(makeFooterView(pollItem))
        }
    }

    private func makeOptionView(_ pollItem: PollItem, index: Int) -> UIView {
        let optionView = PollOptionView(
            title: pollItem.options[index],
            voteCount: pollItem.voters(at: index).count,
            totalVoteCount: pollItem.totalVoteCount,
            isChecked: index == selectedIndex,
            isVotersVisible: !pollItem.anonymous
        )

        optionView.addAction(UIAction { [weak self] _ in
            self?.selectedIndex = index

            self?.render()
        }, for: .touchUpInside)
        optionView.countButton.addAction(UIAction { [weak self] _ in
            self?.onVotersClick?(index)
        }, for: .touchUpInside)
        return optionView
    }

    private func makeFooterView(_ pollItem: PollItem) -> UIView {
        let isVoted = selectedIndex != nil && selectedIndex == myVote
        let requestIndex = isVoted ? nil : selectedIndex
        let infoLabel = UILabel()
        let voteButton = UIButton(type: .system)
        let footerView = UIStackView(arrangedSubviews: [infoLabel, voteButton])

        infoLabel.text = "\(pollItem.totalVoteCount)명 참여 · \(pollItem.anonymous ? "익명 투표" : "공개 투표")"
        infoLabel.font = .systemFont(ofSize: 13)
        infoLabel.textColor = .textTimestamp
        voteButton.setTitle(isVoted ? "투표 취소" : myVote != nil ? "투표 변경" : "투표하기", for: .normal)
        voteButton.setTitleColor(.white, for: .normal)
        voteButton.titleLabel?.font = .systemFont(ofSize: 14)
        voteButton.backgroundColor = selectedIndex == nil ? .systemGray3 : isVoted ? .darkGray : .colorPrimary
        voteButton.layer.cornerRadius = 4
        voteButton.isEnabled = selectedIndex != nil
        voteButton.widthAnchor.constraint(equalToConstant: 84).isActive = true
        voteButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        voteButton.addAction(UIAction { [weak self, weak voteButton] _ in
            // 결과가 오면 다시 그려지므로 그동안 두 번 눌리지 않게 한다
            voteButton?.isEnabled = false
            self?.onVote?(requestIndex)
        }, for: .touchUpInside)
        footerView.alignment = .center
        footerView.spacing = 8
        return footerView
    }
}

private class PollOptionView: UIControl {
    let countButton = UIButton(type: .system)

    init(title: String, voteCount: Int, totalVoteCount: Int, isChecked: Bool, isVotersVisible: Bool) {
        super.init(frame: .zero)
        let checkImageView = UIImageView(image: UIImage(systemName: isChecked ? "largecircle.fill.circle" : "circle"))
        let titleLabel = UILabel()
        let progressView = UIProgressView(progressViewStyle: .default)
        let contentStackView = UIStackView(arrangedSubviews: [titleLabel, progressView])

        checkImageView.tintColor = .colorPrimary
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 14)
        titleLabel.numberOfLines = 0
        progressView.progressTintColor = .colorPrimary
        progressView.progress = totalVoteCount > 0 ? Float(voteCount) / Float(totalVoteCount) : 0
        contentStackView.axis = .vertical
        contentStackView.spacing = 6
        contentStackView.isUserInteractionEnabled = false
        // 공개 투표는 인원수를 누르면 투표한 사람을 보여준다
        countButton.setAttributedTitle(NSAttributedString(string: "\(voteCount)명", attributes: [
            .font: UIFont.systemFont(ofSize: 13),
            .foregroundColor: UIColor.secondaryLabel,
            .underlineStyle: isVotersVisible && voteCount > 0 ? NSUnderlineStyle.single.rawValue : 0
        ]), for: .normal)
        countButton.isUserInteractionEnabled = isVotersVisible && voteCount > 0
        [checkImageView, contentStackView, countButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            checkImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            checkImageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            checkImageView.widthAnchor.constraint(equalToConstant: 22),
            checkImageView.heightAnchor.constraint(equalToConstant: 22),
            contentStackView.leadingAnchor.constraint(equalTo: checkImageView.trailingAnchor, constant: 10),
            contentStackView.trailingAnchor.constraint(equalTo: countButton.leadingAnchor),
            contentStackView.centerYAnchor.constraint(equalTo: centerYAnchor),
            contentStackView.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 4),
            contentStackView.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -4),
            countButton.trailingAnchor.constraint(equalTo: trailingAnchor),
            countButton.topAnchor.constraint(equalTo: topAnchor),
            countButton.bottomAnchor.constraint(equalTo: bottomAnchor),
            countButton.widthAnchor.constraint(equalToConstant: 52)
        ])
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
