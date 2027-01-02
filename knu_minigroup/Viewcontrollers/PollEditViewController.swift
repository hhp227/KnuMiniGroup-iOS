//
//  PollEditViewController.swift
//  knu_minigroup
//
//  Android의 ui.PollEditDialog 대응 — 투표를 새로 만들거나, 아직 아무도 투표하지 않은 투표를 고치는 화면
//

import UIKit

class PollEditViewController: UIViewController, UITextFieldDelegate {
    var onEdited: ((PollItem) -> Void)?

    private let pollItem: PollItem?

    private let questionTextField = UITextField()

    private let optionStackView = UIStackView()

    private let addButton = UIButton(type: .system)

    private let anonymousSwitch = UISwitch()

    private static let maxQuestionLength = 100

    private static let maxOptionLength = 50

    init(pollItem: PollItem? = nil) {
        self.pollItem = pollItem
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = pollItem != nil ? "투표 수정" : "투표 첨부"
        view.backgroundColor = .systemBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "취소", style: .plain, target: self, action: #selector(actionCancel))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "확인", style: .done, target: self, action: #selector(actionConfirm))
        setupViews()
        pollItem?.options.forEach { addOption($0) }
        while optionStackView.arrangedSubviews.count < PollItem.minOptionCount {
            addOption("")
        }
    }

    private func setupViews() {
        let scrollView = UIScrollView()
        let anonymousLabel = UILabel()
        let anonymousStackView = UIStackView(arrangedSubviews: [anonymousLabel, anonymousSwitch])
        let stackView = UIStackView(arrangedSubviews: [questionTextField, optionStackView, addButton, anonymousStackView])

        setupTextField(questionTextField, placeholder: "투표 제목", text: pollItem?.question)
        optionStackView.axis = .vertical
        optionStackView.spacing = 10
        addButton.setTitle("+ 항목 추가", for: .normal)
        addButton.tintColor = .colorPrimary
        addButton.contentHorizontalAlignment = .leading
        addButton.addTarget(self, action: #selector(actionAddOption), for: .touchUpInside)
        anonymousLabel.text = "익명 투표 (누가 투표했는지 표시하지 않음)"
        anonymousLabel.font = .systemFont(ofSize: 14)
        anonymousLabel.numberOfLines = 0
        anonymousSwitch.isOn = pollItem?.anonymous ?? false
        anonymousSwitch.onTintColor = .colorPrimary
        anonymousSwitch.setContentCompressionResistancePriority(.required, for: .horizontal)
        anonymousStackView.alignment = .center
        anonymousStackView.spacing = 8
        stackView.axis = .vertical
        stackView.spacing = 16
        scrollView.keyboardDismissMode = .interactive
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        stackView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(stackView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            stackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            stackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20)
        ])
    }

    private func setupTextField(_ textField: UITextField, placeholder: String, text: String?) {
        textField.placeholder = placeholder
        textField.text = text
        textField.borderStyle = .roundedRect
        textField.returnKeyType = .done
        textField.delegate = self
    }

    @discardableResult
    private func addOption(_ text: String) -> UITextField {
        let textField = UITextField()
        let removeButton = UIButton(type: .system)
        let row = UIStackView(arrangedSubviews: [textField, removeButton])

        setupTextField(textField, placeholder: "항목 입력", text: text)
        removeButton.setImage(UIImage(systemName: "xmark.circle"), for: .normal)
        removeButton.tintColor = .systemGray
        removeButton.accessibilityLabel = "항목 삭제"
        removeButton.widthAnchor.constraint(equalToConstant: 36).isActive = true
        removeButton.addAction(UIAction { [weak self, weak row, weak textField] _ in
            self?.removeOption(row, textField: textField)
        }, for: .touchUpInside)
        optionStackView.addArrangedSubview(row)
        updateAddButton()
        return textField
    }

    private func removeOption(_ row: UIView?, textField: UITextField?) {
        if optionStackView.arrangedSubviews.count > PollItem.minOptionCount {
            row?.removeFromSuperview()
            updateAddButton()
        } else {
            textField?.text = ""
        }
    }

    private func updateAddButton() {
        addButton.isEnabled = optionStackView.arrangedSubviews.count < PollItem.maxOptionCount
    }

    @objc private func actionAddOption() {
        addOption("").becomeFirstResponder()
    }

    @objc private func actionCancel() {
        dismiss(animated: true)
    }

    @objc private func actionConfirm() {
        let question = trimmedText(questionTextField, maxLength: Self.maxQuestionLength)
        // 비워 둔 칸은 항목으로 치지 않는다
        let options = optionStackView.arrangedSubviews
            .compactMap { ($0 as? UIStackView)?.arrangedSubviews.first as? UITextField }
            .map { trimmedText($0, maxLength: Self.maxOptionLength) }
            .filter { !$0.isEmpty }

        if let message = PollItem.validationMessage(question: question, options: options) {
            view.makeToast(message: message)
        } else {
            var editedItem = PollItem(question: question, options: options, anonymous: anonymousSwitch.isOn)

            // 고친 투표는 같은 투표로 남아야 한다
            if let pollItem = pollItem {
                editedItem.createdAt = pollItem.createdAt
            }
            onEdited?(editedItem)
            dismiss(animated: true)
        }
    }

    private func trimmedText(_ textField: UITextField, maxLength: Int) -> String {
        return String((textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxLength))
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}
