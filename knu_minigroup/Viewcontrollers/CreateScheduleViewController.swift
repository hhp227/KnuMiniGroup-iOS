//
//  CreateScheduleViewController.swift
//  knu_minigroup
//
//  Android의 activity.CreateScheduleActivity 대응 — 그룹 일정 추가 화면
//

import UIKit
import Combine

class CreateScheduleViewController: UIViewController {
    // 등록한 일정의 시작일(yyyy-MM-dd)을 넘긴다
    var onScheduleCreated: ((String) -> Void)?

    private let contentTextField = UITextField()

    private let startDatePicker = UIDatePicker()

    private let endDatePicker = UIDatePicker()

    private let activityIndicatorView = UIActivityIndicatorView(style: .large)

    private let viewModel: CreateScheduleViewModel

    private var cancellables = Set<AnyCancellable>()

    init(groupKey: String) {
        viewModel = InjectorUtils.provideCreateScheduleViewModel(groupKey: groupKey)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "일정 추가"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "전송", style: .plain, target: self, action: #selector(actionSend))

        setupViews()
        observeViewModel()
    }

    private func setupViews() {
        let stackView = UIStackView(arrangedSubviews: [
            contentTextField,
            makeSeparator(),
            makeDateRow(title: "시작일", datePicker: startDatePicker),
            makeSeparator(),
            makeDateRow(title: "종료일", datePicker: endDatePicker),
            makeSeparator()
        ])

        contentTextField.placeholder = "일정 내용을 입력하세요."
        contentTextField.font = .systemFont(ofSize: 16)
        endDatePicker.minimumDate = startDatePicker.date
        startDatePicker.addTarget(self, action: #selector(startDateChanged), for: .valueChanged)
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        activityIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stackView)
        view.addSubview(activityIndicatorView)
        NSLayoutConstraint.activate([
            contentTextField.heightAnchor.constraint(equalToConstant: 56),
            stackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            stackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            activityIndicatorView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicatorView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    private func makeDateRow(title: String, datePicker: UIDatePicker) -> UIStackView {
        let label = UILabel()
        let row = UIStackView(arrangedSubviews: [label, datePicker])

        label.text = title
        label.font = .systemFont(ofSize: 16)
        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .compact
        datePicker.setContentHuggingPriority(.required, for: .horizontal)
        row.alignment = .center
        row.heightAnchor.constraint(equalToConstant: 56).isActive = true
        return row
    }

    private func makeSeparator() -> UIView {
        let separatorView = UIView()

        separatorView.backgroundColor = .systemGray4
        separatorView.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return separatorView
    }

    private func observeViewModel() {
        viewModel.$isLoading
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isLoading in
                self?.navigationItem.rightBarButtonItem?.isEnabled = !isLoading
                if isLoading {
                    self?.activityIndicatorView.startAnimating()
                } else {
                    self?.activityIndicatorView.stopAnimating()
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
        viewModel.$result
            .receive(on: DispatchQueue.main)
            .sink { [weak self] startDate in
                if let startDate = startDate {
                    self?.onScheduleCreated?(startDate)
                    self?.navigationController?.popViewController(animated: true)
                }
            }
            .store(in: &cancellables)
    }

    // 시작일을 종료일 뒤로 옮기면 종료일도 따라간다
    @objc private func startDateChanged() {
        endDatePicker.minimumDate = startDatePicker.date
        if endDatePicker.date < startDatePicker.date {
            endDatePicker.date = startDatePicker.date
        }
    }

    @objc private func actionSend() {
        view.endEditing(true)
        viewModel.actionSend(content: contentTextField.text ?? "", startDate: startDatePicker.date, endDate: endDatePicker.date)
    }
}
