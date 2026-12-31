//
//  WriteInputTextTableViewCell.swift
//  knu_minigroup
//
//  Created by 홍희표 on 2021/04/02.
//  Copyright © 2021 홍희표. All rights reserved.
//

import UIKit

class WriteInputTextTableViewCell: UITableViewCell, UITextViewDelegate {
    @IBOutlet weak var inputTitleTextView: UITextView!
    
    @IBOutlet weak var inputContentTextView: UITextView!
    
    var heightDelegateFunc: ((WriteInputTextTableViewCell, UITextView) -> Void)?

    // UITextView에는 플레이스홀더가 없어 라벨을 얹는다 (Android write_text.xml의 hint 대응)
    private let titlePlaceholderLabel = UILabel()

    private let contentPlaceholderLabel = UILabel()

    override func awakeFromNib() {
        super.awakeFromNib()
        inputTitleTextView.delegate = self
        inputContentTextView.delegate = self
        addPlaceholder(titlePlaceholderLabel, text: "제목을 입력하세요.", to: inputTitleTextView)
        addPlaceholder(contentPlaceholderLabel, text: "내용을 입력하세요.", to: inputContentTextView)
        updatePlaceholders()
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
    }

    // 코드로 넣은 글은 textViewDidChange가 불리지 않으므로 플레이스홀더도 여기에서 함께 갱신한다
    func setText(title: String?, content: String?) {
        inputTitleTextView.text = title
        inputContentTextView.text = content
        updatePlaceholders()
    }

    private func addPlaceholder(_ label: UILabel, text: String, to textView: UITextView) {
        label.text = text
        label.font = textView.font
        label.textColor = .placeholderText
        label.translatesAutoresizingMaskIntoConstraints = false
        textView.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: textView.topAnchor, constant: textView.textContainerInset.top),
            label.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: textView.textContainerInset.left + textView.textContainer.lineFragmentPadding)
        ])
    }

    private func updatePlaceholders() {
        titlePlaceholderLabel.isHidden = !inputTitleTextView.text.isEmpty
        contentPlaceholderLabel.isHidden = !inputContentTextView.text.isEmpty
    }

    func textViewDidChange(_ textView: UITextView) {
        updatePlaceholders()
        // 제목은 한 줄 고정이라 높이를 다시 잴 필요가 없다
        if textView === inputContentTextView, let updateHeightOfRow = heightDelegateFunc {
            updateHeightOfRow(self, textView)
        }
    }
}
