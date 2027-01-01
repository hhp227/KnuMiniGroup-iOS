//
//  DefaultSettingViewController.swift
//  knu_minigroup
//
//  Android의 fragment.DefaultSettingFragment 대응 — 소모임 설정의 모임정보 탭
//

import UIKit
import Combine

class DefaultSettingViewController: UIViewController {
    var onGroupChanged: ((GroupItem) -> Void)?

    // SettingsViewController가 이 탭을 보일 때 내비게이션 바에 올린다
    private(set) lazy var saveButton = UIBarButtonItem(title: "저장", style: .plain, target: self, action: #selector(actionSave))

    private let titleTextField = UITextField()

    private let coverImageView = UIImageView()

    private let descriptionTextView = UITextView()

    private let descriptionPlaceholderLabel = UILabel()

    private let autoJoinRadioButton = RadioButton(frame: .zero)

    private let approvalRadioButton = RadioButton(frame: .zero)

    private let activityIndicatorView = UIActivityIndicatorView(style: .large)

    private let viewModel: DefaultSettingViewModel

    private lazy var imagePicker = ImagePicker(viewController: self) { [weak self] image in
        self?.viewModel.image = image
        self?.coverImageView.image = image
    }

    private var cancellables = Set<AnyCancellable>()

    init(groupKey: String) {
        viewModel = InjectorUtils.provideDefaultSettingViewModel(groupKey: groupKey)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        setupViews()
        observeViewModel()
        viewModel.fetchGroup()
    }

    private func setupViews() {
        let scrollView = UIScrollView()
        let joinTypeLabel = UILabel()
        let joinTypeRow = UIStackView(arrangedSubviews: [joinTypeLabel, autoJoinRadioButton, approvalRadioButton])
        let stackView = UIStackView(arrangedSubviews: [
            makePaddedRow(titleTextField),
            makeSeparator(),
            coverImageView,
            descriptionTextView,
            makeSeparator(),
            makePaddedRow(joinTypeRow)
        ])

        titleTextField.placeholder = "그룹 이름 입력"
        titleTextField.font = .systemFont(ofSize: 18)
        titleTextField.clearButtonMode = .whileEditing
        titleTextField.returnKeyType = .done
        titleTextField.delegate = self
        coverImageView.image = UIImage(named: "add_photo")
        coverImageView.contentMode = .scaleAspectFill
        coverImageView.clipsToBounds = true
        coverImageView.isUserInteractionEnabled = true
        coverImageView.accessibilityLabel = "커버 이미지"
        coverImageView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(coverImageClick)))
        descriptionTextView.font = .systemFont(ofSize: 16)
        descriptionTextView.textContainerInset = UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6)
        descriptionTextView.isScrollEnabled = false
        descriptionTextView.delegate = self
        descriptionPlaceholderLabel.translatesAutoresizingMaskIntoConstraints = false
        descriptionPlaceholderLabel.text = "그룹 설명을 입력하세요."
        descriptionPlaceholderLabel.font = descriptionTextView.font
        descriptionPlaceholderLabel.textColor = .placeholderText
        descriptionTextView.addSubview(descriptionPlaceholderLabel)
        joinTypeLabel.text = "가입방식"
        joinTypeRow.distribution = .fillEqually
        for (radioButton, title) in [(autoJoinRadioButton, "자동 승인"), (approvalRadioButton, "승인 확인")] {
            radioButton.setTitle(title, for: .normal)
            radioButton.setTitleColor(.label, for: .normal)
            radioButton.titleLabel?.font = .systemFont(ofSize: 15)
            radioButton.addTarget(self, action: #selector(joinTypeChanged(_:)), for: .touchUpInside)
        }
        setAutoJoin(true)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.keyboardDismissMode = .interactive
        activityIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(stackView)
        view.addSubview(activityIndicatorView)
        NSLayoutConstraint.activate([
            coverImageView.heightAnchor.constraint(equalToConstant: 275),
            descriptionTextView.heightAnchor.constraint(greaterThanOrEqualToConstant: 160),
            descriptionPlaceholderLabel.topAnchor.constraint(equalTo: descriptionTextView.topAnchor, constant: 10),
            descriptionPlaceholderLabel.leadingAnchor.constraint(equalTo: descriptionTextView.leadingAnchor, constant: 11),
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // 키보드가 올라오면 그만큼 줄어 입력 중인 설명이 가려지지 않는다
            scrollView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            activityIndicatorView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicatorView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func makePaddedRow(_ contentView: UIView) -> UIView {
        let row = UIStackView(arrangedSubviews: [contentView])

        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
        row.heightAnchor.constraint(equalToConstant: 54).isActive = true
        return row
    }

    private func makeSeparator() -> UIView {
        let separatorView = UIView()

        separatorView.backgroundColor = .systemGray5
        separatorView.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return separatorView
    }

    private func observeViewModel() {
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                self?.saveButton.isEnabled = !isLoading
                if isLoading {
                    self?.activityIndicatorView.startAnimating()
                } else {
                    self?.activityIndicatorView.stopAnimating()
                }
            }
            .store(in: &cancellables)
        viewModel.$groupItem
            .receive(on: DispatchQueue.main)
            .sink { [weak self] groupItem in
                if let groupItem = groupItem {
                    self?.bind(groupItem)
                }
            }
            .store(in: &cancellables)
        viewModel.$updatedGroupItem
            .receive(on: DispatchQueue.main)
            .sink { [weak self] groupItem in
                if let groupItem = groupItem {
                    self?.onGroupChanged?(groupItem)
                }
            }
            .store(in: &cancellables)
        viewModel.$message
            .receive(on: DispatchQueue.main)
            .sink { [weak self] message in
                if let message = message {
                    self?.view.makeToast(message: message)
                }
            }
            .store(in: &cancellables)
    }

    private func bind(_ groupItem: GroupItem) {
        titleTextField.text = groupItem.name
        descriptionTextView.text = groupItem.groupDescription
        updateDescriptionPlaceholder()
        setAutoJoin(groupItem.joinType != "1")
        if viewModel.image == nil {
            showSavedCover()
        }
    }

    private func showSavedCover() {
        coverImageView.loadImage(viewModel.groupItem?.image, placeholder: UIImage(named: "add_photo"))
    }

    private func setAutoJoin(_ isAutoJoin: Bool) {
        autoJoinRadioButton.isOn = isAutoJoin
        approvalRadioButton.isOn = !isAutoJoin
    }

    private func updateDescriptionPlaceholder() {
        descriptionPlaceholderLabel.isHidden = !(descriptionTextView.text ?? "").isEmpty
    }

    @objc private func joinTypeChanged(_ sender: RadioButton) {
        setAutoJoin(sender === autoJoinRadioButton)
    }

    // "이미지 없음"은 새로 고른 사진만 취소하고 저장된 커버로 되돌린다
    @objc private func coverImageClick() {
        view.endEditing(true)
        imagePicker.show(title: "이미지 선택", sourceView: coverImageView) { [weak self] in
            self?.viewModel.image = nil
            self?.showSavedCover()
        }
    }

    @objc private func actionSave() {
        view.endEditing(true)
        viewModel.updateGroup(
            title: (titleTextField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            description: (descriptionTextView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            isAutoJoin: autoJoinRadioButton.isOn
        )
    }
}

extension DefaultSettingViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

extension DefaultSettingViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        updateDescriptionPlaceholder()
    }
}
